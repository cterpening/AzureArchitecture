import { readFileSync } from "node:fs";
import { createCompiler } from "dax-sql";
import { tmslToModel } from "dax-sql/formats/tmsl.js";

const load = name => JSON.parse(readFileSync(new URL(name, import.meta.url), "utf8"));
const model = tmslToModel(load("./RetailMetrics.SemanticModel/model.bim"));
const queries = load("./queries.json");
const compiled = {};
for (const [scenario, roles] of Object.entries({
  owner: [], tools: ["Tools readers"], hardware: ["Hardware readers"], both: ["Tools readers", "Hardware readers"]
})) {
  const compiler = createCompiler(model, {roles, tableSource: table => '"'+table.source.entity+'"'});
  compiled[scenario] = Object.fromEntries(Object.entries(queries).map(([key, dax]) => [key, compiler.compile(dax).sql]));
}
process.stdout.write(JSON.stringify(compiled));
