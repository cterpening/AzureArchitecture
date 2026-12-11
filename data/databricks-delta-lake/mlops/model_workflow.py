# Databricks notebook source
"""Train, evaluate and score a shipment-duration regressor using versioned lakehouse data."""
import json
import math
import re

import mlflow
from mlflow import MlflowClient
from mlflow.models import infer_signature
import numpy as np
import pandas as pd
from sklearn.dummy import DummyRegressor
from sklearn.linear_model import Ridge
from sklearn.metrics import mean_absolute_error
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler


FEATURES = ["distance_km", "units"]
TARGET = "minutes"
TABLE = re.compile(r"[A-Za-z_][A-Za-z0-9_]*\.[A-Za-z_][A-Za-z0-9_]*\.[A-Za-z_][A-Za-z0-9_]*\Z")


def validated(frame):
    required = ["shipment_id", "split", *FEATURES, TARGET]
    data = frame[required].copy()
    if data.isna().any().any() or data.shipment_id.duplicated().any() or not data.shipment_id.map(
        lambda value: isinstance(value, str) and bool(value.strip())
    ).all():
        raise ValueError("Each row requires a unique shipment ID and complete features, label and split.")
    if set(data.split.unique()) != {"train", "holdout"} or any(len(part) < 2 for _, part in data.groupby("split")):
        raise ValueError("Supply separate train and holdout partitions with at least two shipments each.")
    numeric = data[[*FEATURES, TARGET]].to_numpy(dtype=float)
    if not np.isfinite(numeric).all() or (numeric < 0).any():
        raise ValueError("Shipment measurements must be finite and nonnegative.")
    data[[*FEATURES, TARGET]] = numeric
    return data.sort_values("shipment_id")


def train(data, *, model_name, experiment, source, version, strategy, alpha):
    data = validated(data)
    subset = data[data.split == "train"]
    if strategy == "ridge" and math.isfinite(alpha) and alpha > 0:
        estimator = make_pipeline(StandardScaler(), Ridge(alpha=alpha))
    elif strategy == "mean":
        estimator = DummyRegressor(strategy="mean")
    else:
        raise ValueError("Choose ridge with a positive finite alpha, or the mean reference estimator.")
    x, y = subset[FEATURES], subset[TARGET]
    estimator.fit(x, y)
    prediction = estimator.predict(x)
    mlflow.set_experiment(experiment)
    with mlflow.start_run(run_name="shipment-training") as run:
        mlflow.log_params({"strategy": strategy, "alpha": alpha, "feature_table": source,
                           "delta_version": version, "train_rows": len(x)})
        mlflow.log_metric("training_mae_minutes", mean_absolute_error(y, prediction))
        model = mlflow.sklearn.log_model(estimator, name="duration", input_example=x.iloc[:2],
                                         signature=infer_signature(x, prediction), registered_model_name=model_name)
        return str(model.registered_model_version), run.info.run_id


def evaluate(data, *, model_name, candidate, experiment, max_mae, min_improvement):
    if not all(math.isfinite(v) and v >= 0 for v in (max_mae, min_improvement)):
        raise ValueError("Evaluation limits must be finite nonnegative numbers of minutes.")
    data = validated(data)
    holdout = data[data.split == "holdout"]
    x, y = holdout[FEATURES], holdout[TARGET]
    client = MlflowClient()
    champion = client.get_registered_model(model_name).aliases.get("champion")
    def error(version):
        model = mlflow.sklearn.load_model(f"models:/{model_name}/{version}")
        return float(mean_absolute_error(y, model.predict(x)))
    candidate_mae = error(candidate)
    prior_mae = error(champion) if champion and str(champion) != str(candidate) else None
    passes = candidate_mae <= max_mae and (prior_mae is None or prior_mae - candidate_mae >= min_improvement)
    mlflow.set_experiment(experiment)
    with mlflow.start_run(run_name="shipment-evaluation") as run:
        mlflow.log_params({"candidate": candidate, "previous": champion or "none", "holdout_rows": len(x),
                           "max_mae_minutes": max_mae, "min_improvement_minutes": min_improvement})
        mlflow.log_metric("candidate_mae_minutes", candidate_mae)
        if prior_mae is not None:
            mlflow.log_metric("previous_mae_minutes", prior_mae)
        mlflow.set_tag("promotion", "accepted" if passes else "rejected")
        if passes and str(champion) != str(candidate):
            client.set_registered_model_alias(model_name, "champion", candidate)
        return {"promoted": passes, "selected_version": str(candidate) if passes else champion,
                "candidate_mae": candidate_mae, "previous_mae": prior_mae, "evaluation_run": run.info.run_id}


def score(data, model_name, selected):
    if not selected:
        raise ValueError("No model passed the bootstrap threshold.")
    inputs = validated(data)
    model = mlflow.sklearn.load_model(f"models:/{model_name}/{selected}")
    result = inputs[["shipment_id"]].copy()
    result["predicted_minutes"] = model.predict(inputs[FEATURES])
    result["model_version"] = str(selected)
    return result


def execute(spark, widgets, task_values):
    config = json.loads(widgets.get("configuration"))
    for field in ("source_table", "model_name", "prediction_table"):
        if not TABLE.fullmatch(config[field]):
            raise ValueError(f"Use a three-part Unity Catalog name for {field}.")
    if config["source_table"].lower() == config["prediction_table"].lower():
        raise ValueError("Keep source features and output predictions in separate Delta tables.")
    limit = config["max_rows"]
    version = config["source_version"]
    if not isinstance(limit, int) or not 4 <= limit <= 100000 or not isinstance(version, int) or version < 0:
        raise ValueError("Supply a nonnegative Delta version and a row bound between 4 and 100000.")
    mlflow.set_registry_uri("databricks-uc")
    data = (spark.read.format("delta").option("versionAsOf", version).table(config["source_table"])
            .select("shipment_id", "split", *FEATURES, TARGET).limit(limit + 1).toPandas())
    if len(data) > limit:
        raise ValueError("Input exceeds the configured single-driver training bound.")
    name = config["model_name"]
    stage = widgets.get("stage")
    if stage == "train":
        candidate, run_id = train(data, model_name=name, experiment=config["experiment"], source=config["source_table"],
                                  version=version, strategy=config["strategy"], alpha=config["alpha"])
        task_values.set(key="version", value=candidate)
        task_values.set(key="tracking_run", value=run_id)
    elif stage == "evaluate":
        result = evaluate(data, model_name=name, candidate=widgets.get("candidate"), experiment=config["experiment"],
                          max_mae=config["max_mae"], min_improvement=config["min_improvement"])
        if not result["selected_version"]:
            raise ValueError("No model passed bootstrap evaluation.")
        task_values.set(key="selected", value=str(result["selected_version"]))
    elif stage == "score":
        run_id = widgets.get("job_run")
        result = score(data, name, widgets.get("selected"))
        result["source_version"] = version
        result["job_run"] = run_id
        (spark.createDataFrame(result).write.format("delta").mode("append")
         .option("txnAppId", f"shipment-score-{name}-{run_id}").option("txnVersion", 0)
         .saveAsTable(config["prediction_table"]))
    else:
        raise ValueError("Unknown workflow stage.")


if "dbutils" in globals():
    for key in ("configuration", "stage", "candidate", "selected", "job_run"):
        dbutils.widgets.text(key, "")
    execute(spark, dbutils.widgets, dbutils.jobs.taskValues)
