// Writes Pi Roam's models.json (pi's format) to argv[2]; Pi Roam lists no catalog for a custom endpoint itself.
import { mkdirSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { config, discover, piModels, providerFor } from "./discover.mjs";

const file = process.argv[2];
const providers = {};
for (const [group, { api, models }] of Object.entries(await discover())) {
  const { id, ...provider } = providerFor(config.pi, group, api);
  providers[id] = { ...provider, models: piModels(models) };
}

// Pi Roam reads the file live, so never leave it half-written.
mkdirSync(dirname(file), { recursive: true });
const temporary = `${file}.${process.pid}.tmp`;
writeFileSync(temporary, `${JSON.stringify({ providers }, null, 2)}\n`);
renameSync(temporary, file);
