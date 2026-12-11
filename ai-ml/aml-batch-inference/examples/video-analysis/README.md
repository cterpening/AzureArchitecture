# Classify timestamped video frames in Azure Machine Learning

This runnable batch example trains a nearest-centroid model on labeled RGB observations and uses it to classify frames from a machine-status indicator. It joins each prediction to a named segment using the frame's presentation timestamp. Each interval is half-open, measured in milliseconds from the video track's start. Intervals with no decoded frame are recorded explicitly. The controlled fixture exercises the processing path. Real cameras need representative labeled footage and held-out evaluation for their lighting and optics. [Microsoft’s video analysis architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/analyze-video-computer-vision-machine-learning)

## Run locally

Use Python 3.12 or 3.13. From this directory, run the commands below. The generated lossless clip contains four frames with timestamps of 0, 100, 300 and 400 milliseconds. Two frames classify as `stop` in the first segment. No frame falls in the gap. The final two segments each have one `run` prediction.

```sh
python -m pip install av==19.0.2 Pillow==13.0.0
python make_fixture.py clip.mkv
python video_analysis.py train --calibration calibration.csv --version 1 --output model
python video_analysis.py score --video clip.mkv --segments segments.json --model model --output scores
python -m unittest -v test_video.py
```

Each JSONL result starts with the hashes of the actual video, segment list and trained model. Frame records include the timestamp, segment ID and predicted label. One summary record per segment reports observed frame counts. A retry with identical inputs atomically replaces the same result. A new model or input has a different result name. A failed decode leaves prior results available.

## Submit to Azure Machine Learning

Enable `enable_video_analysis` (Terraform) or `enableVideoAnalysis` (Bicep). The starter creates `videosource` and `videoresults` as separate private ADLS filesystems and identity-based Azure ML datastores. The compute identity reads the former and contributes to the latter. Get the actual compute name from Terraform's `batch_compute_cluster_name` or Bicep's `batchClusterName`.

Upload the generated clip and [segment intervals](segments.json) as `demo/clip.mkv` and `demo/segments.json` under `videosource` using a permitted producer identity. Register the trained model directory under an explicit version. From this directory, submit the command job to the same workspace. The job pins its model version and uses a content-addressed base image and pinned video libraries. [Azure ML command jobs](https://learn.microsoft.com/en-us/azure/machine-learning/reference-yaml-job-command?view=azureml-api-2)

```powershell
az ml model create -g $group -w $workspace --name line-status-rgb --version 1 --type custom_model --path model
$job = az ml job create -g $group -w $workspace -f score.yml --set compute="azureml:$compute" --query name -o tsv
az ml job stream -g $group -w $workspace -n $job
az ml job download -g $group -w $workspace -n $job --output-name analysis --download-path retrieved
```

Compare the downloaded frame timestamps, labels, segment summaries and input fingerprints with the local run. Confirm that the compute identity can access the two datastores with the documented roles. Image build, model retrieval, cluster capacity and storage networking require a live workspace. This example implements the versioned Machine Learning scoring stage. It accepts a prepared segment list and does not provision a production video ingest trigger or a hosted vision labeling service.
