import { config, discover, piModels, providerFor } from "./discover.mjs";

export default async function (pi: any) {
  const groups = await discover();
  for (const [group, { api, models }] of Object.entries(groups) as [string, { api: string; models: any[] }][]) {
    const { id, ...provider } = providerFor(config.pi, group, api);
    pi.registerProvider(id, { ...provider, models: piModels(models) });
  }
}
