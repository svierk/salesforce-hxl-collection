# Salesforce HXL Collection

[![Validation](https://github.com/svierk/salesforce-hxl-collection/actions/workflows/ci.yml/badge.svg)](https://github.com/svierk/salesforce-hxl-collection/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Reusable [Headless Experience Layer](https://developer.salesforce.com/docs/platform/hxl/) (HXL) widgets for Claude, ChatGPT, Slackbot and the Agentforce panel - the HXL counterpart of the [Awesome LWC Collection](https://github.com/svierk/awesome-lwc-collection).

An Apex invocable action returns a **view** - a list, a record card or a row of key figures - built with the `HxlView` contract. The collection's widgets and Lightning types render that view in every channel, so a team's tool writes no widget JSON, no Lightning types and no wrapper.

> **Beta.** HXL is a beta on Winter '27 (API 68.0) and changes with every release. The collection stays on `v0.x` until it is generally available; every release names the Salesforce release it was verified on.

<p>
  <img src="images/widgets/hxlItemListWidget/claude-light.png" alt="Top accounts as a ranked list in Claude" width="32%">
  <img src="images/widgets/hxlCardWidget/claude-light.png" alt="An account as a record card in Claude" width="32%">
  <img src="images/widgets/hxlStatsWidget/claude-light.png" alt="Pipeline key figures in Claude" width="32%">
</p>

## Widgets

| Widget              | View               | Shows                                                  |
| ------------------- | ------------------ | ------------------------------------------------------ |
| `hxlItemListWidget` | `HxlView.ItemList` | A ranked or plain list with avatars, values and badges |
| `hxlCardWidget`     | `HxlView.Card`     | One record: header, label-value fields, actions        |
| `hxlStatsWidget`    | `HxlView.Stats`    | A row of key figures with coloured trends              |

Every view has an empty and an error state and up to one primary action - a link or a follow-up message to the client.

## Channels

The widgets are built for every channel HXL supports. What has been checked so far, on Winter '27:

| Channel                           | Status                                                                                                      |
| --------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| Claude                            | ✅ All three widgets through the MCP renderer that Claude embeds (`mcp-try render`) - light, dark and empty |
| Agentforce panel (employee agent) | ✅ The item list in the panel; all three widgets through the sample agent, a card on every turn             |
| ChatGPT                           | ⏳ Not yet verified - connects like Claude, through the same MCP server                                     |
| Slackbot                          | ⏳ Not yet verified - Slackbot with [Block Kit](https://docs.slack.dev/block-kit/) renders no HXL widgets   |

A channel counts as verified once the widgets rendered in it. A preview in the [HXL Playground](https://www.headlessexperiencelayer.com) does not count.

## A tool in a few lines

```apex
@InvocableMethod(label='Get Top Accounts' description='Ranks accounts by annual revenue. Takes exactly one request per call.')
global static List<HxlView.ItemListResult> getTopAccounts(List<Request> requests) {
  List<HxlView.ItemListResult> results = new List<HxlView.ItemListResult>();
  for (Request request : requests) {
    HxlView.ItemList view = new HxlView.ItemList('Top accounts').asRanking().whenEmpty('No accounts yet.');
    for (Account account : [SELECT Name, AnnualRevenue FROM Account WITH USER_MODE ORDER BY AnnualRevenue DESC NULLS LAST LIMIT 5]) {
      view.add(new HxlView.Item(account.Name).withValue(HxlFormat.money(account.AnnualRevenue)));
    }
    results.add(new HxlView.ItemListResult(view));
  }
  return results;
}
```

Then point the tool at the widget: `<uiResource>hxlItemList</uiResource>` in your MCP server definition, or `complex_data_type_name: "c__hxlItemList"` on the action's `view` output in an Agentforce agent. The [samples](samples/main/default/classes) show all three views end to end, with tests.

## Install

The collection itself is `force-app`: the `HxlView` contract, the widgets, their Lightning types and a permission set. `samples/` adds four sample tools, an MCP server and its External Client App; `agent/` a sample Agentforce employee agent.

```bash
# a new scratch org with everything, MCP server activated
npm run setup -- --target-org hxl --scratch --dev-hub <Dev Hub alias> --activate

# an existing sandbox or Developer Edition org
npm run setup -- --target-org <alias> [--enable-hxl] [--activate]
```

The setup is safe to run again: it checks the org first and only changes what is missing. It refuses production orgs and never changes your default org. Org-wide changes are opt-in or named in its output - `--enable-hxl` accepts the HXL beta terms, `--activate` opens the org to MCP clients, and a Trusted URL for the org's My Domain keeps record links working in the Agentforce panel (`--skip-trusted-url` to leave it out).

At the end it prints the MCP server URL and the OAuth client ID to connect Claude or another MCP client. An External Client App created before December 2026 keeps working until December 8, 2027; the setup leaves it untouched. Do not delete it, because it cannot be created again.

### Connect Claude

Since December 2026, Salesforce accepts no new External Client App with the MCP scope. In a new org the setup prints no client ID; register the client as an agent instead, and Salesforce creates its app:

1. Assign yourself the permission set: `sf org assign permset -n HeadlessToolkitManage -o <alias>`. Users who only sign in do not need it.
2. Open **Headless Toolkit** from the App Launcher and choose **Register an agent**.
3. For claude.ai, choose **On a provider's server** and enter the redirect URL `https://claude.ai/api/mcp/auth_callback`. An agent **On a user's local machine** takes only a `localhost` address.
4. Optionally pick a permission set that limits who can use the agent.
5. Open the agent under **Agent Identity** and copy its consumer key, for claude.ai also the consumer secret.

Then add a custom connector in Claude with the server URL and these values. In production, Salesforce requires usage-based billing for this ([setup guide](https://developer.salesforce.com/docs/platform/hosted-mcp-servers/guide/setup-overview.html)).

## Documentation

- [DESIGN.md](DESIGN.md) - the contract and its rules, the repository structure, CI and what was verified in which org and release.
- [HXL Hero](https://github.com/svierk/salesforce-skills) - the skill this collection is built and checked with.

## Contributing

Commits follow [Conventional Commits](https://www.conventionalcommits.org/) with a scope, e.g. `feat(widgets): ...`, `fix(contract): ...`, `chore(ci): ...`. Before a pull request: `npm run prettier:verify`, `npm run types:check` and `npm run test:scripts`.

## License

[MIT](LICENSE)
