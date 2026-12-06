#!/usr/bin/env node
// Writes the three Lightning types of every view of the collection from its
// widget's schema.json, so that the renderers bind exactly the widget's
// attributes - no more, no fewer:
//
//   hxl<View>/                 Agentforce: Apex-backed type + renderer ({!$attrs.<a>})
//   hxl<View>Mcp/              MCP: envelope type + renderer ({!$attrs.outputValues.view.<a>})
//   hxl<View>McpResponse/      MCP: response type - the action's one output, view
//
//   node scripts/generate-view-types.mjs [--check]
//
// --check writes nothing and exits with 1 when a type on disk differs.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const BASE = join(ROOT, 'force-app', 'main', 'default');

/** Every view of the contract: its HxlView inner class and its label. */
export const VIEWS = [
  { name: 'ItemList', label: 'Item List' },
  { name: 'Card', label: 'Card' },
  { name: 'Stats', label: 'Stats' }
];

const lower = (name) => name.charAt(0).toLowerCase() + name.slice(1);

export function typesFor(view, widgetSchema) {
  const base = `hxl${view.name}`;
  const widget = `${base}Widget`;
  const attributes = Object.keys(widgetSchema.properties.attributes.properties);
  const renderer = (prefix) => ({
    renderer: {
      componentOverrides: {
        $: {
          definition: `@widget/c/${widget}`,
          attributes: Object.fromEntries(attributes.map((a) => [a, `{!$attrs.${prefix}${a}}`]))
        }
      }
    }
  });
  const apexType = `@apexClassType/c__HxlView$${view.name}`;
  return {
    [`${base}/schema.json`]: {
      title: `HXL ${view.label}`,
      description: `An HxlView.${view.name} as action output in Agentforce, rendered by ${widget}`,
      'lightning:type': apexType
    },
    [`${base}/renderer.json`]: renderer(''),
    [`${base}McpResponse/schema.json`]: {
      title: `HXL ${view.label} Response`,
      description: `Output values of an action that returns HxlView.${view.name}Result`,
      type: 'object',
      'lightning:type': 'lightning__objectType',
      'lightning:tags': ['mcp'],
      unevaluatedProperties: false,
      properties: { view: { title: 'View', 'lightning:type': apexType } }
    },
    [`${base}Mcp/schema.json`]: {
      title: `HXL ${view.label} MCP`,
      description: `Result of an MCP tool that returns HxlView.${view.name}Result, rendered by ${widget}`,
      type: 'object',
      'lightning:type': 'lightning__objectType',
      'lightning:tags': ['mcp'],
      unevaluatedProperties: false,
      properties: {
        actionName: { title: 'Action Name', 'lightning:type': 'lightning__textType' },
        isSuccess: { title: 'Is Success', 'lightning:type': 'lightning__booleanType' },
        outputValues: { title: 'Output Values', 'lightning:type': `c__${base}McpResponse` }
      }
    },
    [`${base}Mcp/renderer.json`]: renderer('outputValues.view.')
  };
}

function main() {
  const check = process.argv.includes('--check');
  let differences = 0;
  for (const view of VIEWS) {
    const schemaPath = join(BASE, 'uiWidgets', `${lower(`Hxl${view.name}`)}Widget`, 'schema.json');
    if (!existsSync(schemaPath)) {
      console.log(`skip ${view.name}: no widget schema yet`);
      continue;
    }
    const files = typesFor(view, JSON.parse(readFileSync(schemaPath, 'utf8')));
    for (const [relative, content] of Object.entries(files)) {
      const path = join(BASE, 'lightningTypes', relative);
      const text = `${JSON.stringify(content, null, 2)}\n`;
      const current = existsSync(path) ? readFileSync(path, 'utf8') : null;
      if (current === text) continue;
      differences++;
      if (check) {
        console.log(`differs: lightningTypes/${relative}`);
      } else {
        mkdirSync(dirname(path), { recursive: true });
        writeFileSync(path, text);
        console.log(`wrote: lightningTypes/${relative}`);
      }
    }
  }
  if (check && differences) process.exit(1);
  if (!differences) console.log('Lightning types are up to date.');
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
