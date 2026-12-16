# Salesforce HXL Collection - design

> Draft, December 2026. The view-model contract was checked in a scratch org on Winter '27 (API 68.0) on 5 December 2026 - see [Spike results](#spike-results). Points still marked **[verify]** are open.

A collection of reusable Salesforce Headless Experience Layer (HXL) widgets for Claude, ChatGPT, Slackbot and the Agentforce panel - the HXL counterpart of the [Awesome LWC Collection](https://github.com/svierk/awesome-lwc-collection), built and checked with the [HXL Hero](https://github.com/svierk/salesforce-skills) skill.

## The idea in one paragraph

A widget is tied to the data shape of the tool that feeds it: its schema types list items as `@apexClassType/c__<Class>$<Inner>`. If every tool has its own classes, every widget is single-use. The collection therefore ships a **view-model contract**: a small set of global Apex classes (`HxlView.ItemList`, later `HxlView.Card` and `HxlView.Stats`) that the widgets and Lightning types bind to. A team's tool only queries its records and shapes them into one of these views. It writes no widget JSON and no Lightning types - two tools sharing one envelope type and one MCP resource is verified.

```text
your Apex tool ──returns──▶ HxlView.ItemListResult { view: HxlView.ItemList }
                                        │
               ┌────────────────────────┴────────────────────────┐
        MCP channel                                     Agentforce channel
  hxlItemListMcp (envelope)                        hxlItemList (Apex-backed)
  └ outputValues: hxlItemListMcpResponse           └ @apexClassType/c__HxlView$ItemList
               └────────────────────────┬────────────────────────┘
                               hxlItemListWidget
```

One action serves both channels: it returns one output, `view`. The Agentforce agent targets the tool class directly (no wrapper class as in Polyglot Arcade), and the MCP renderer binds through the wrapper object, `{!$attrs.outputValues.view.<field>}`.

## Repository structure

Mirrors the Awesome LWC Collection where it can: one SFDX project, a VitePress docs site generated from per-widget READMEs, CI from the DevOps Starter Kit. Files marked ✓ exist after the spike.

```text
salesforce-hxl-collection/
├── force-app/main/default/                   # the collection - deploys into any org with HXL on
│   ├── classes/
│   │   ├── HxlView.cls ✓                     # the contract: views, items, actions, builders
│   │   ├── HxlFormat.cls ✓                   # numbers, money, dates, initials as text in the user's locale
│   │   └── HxlViewTest.cls, HxlFormatTest.cls ✓   # 100 % coverage without the samples
│   ├── uiWidgets/
│   │   ├── hxlItemListWidget/ ✓              # ranked or plain list, leaderboard (+ README.md = public)
│   │   ├── hxlCardWidget/ ✓                  # one record: header, fields, actions
│   │   └── hxlStatsWidget/ ✓                 # a row of KPIs with coloured trends
│   ├── lightningTypes/
│   │   ├── hxlItemList/ ✓                    # Agentforce: Apex-backed type + renderer
│   │   ├── hxlItemListMcp/ ✓                 # MCP: envelope type + renderer
│   │   ├── hxlItemListMcpResponse/ ✓         # MCP: response type ({ view })
│   │   └── hxlCard*/, hxlStats*/ ✓           # the same three per view - generated, see scripts
│   └── permissionsets/
│       └── HXL_Collection_User ✓             # classAccesses for HxlView, HxlFormat
├── samples/main/default/                     # second package directory: demo and end-to-end test
│   ├── classes/
│   │   ├── HxlSampleTopAccounts.cls ✓        # → hxlItemListWidget, ranked
│   │   ├── HxlSampleNextOpportunities.cls ✓  # → hxlItemListWidget, plain - the same widget
│   │   ├── HxlSampleAccountCard.cls ✓        # → hxlCardWidget
│   │   ├── HxlSamplePipelineStats.cls ✓      # → hxlStatsWidget
│   │   └── HxlSampleTestData.cls + *Test.cls ✓  # incl. a user without access
│   ├── mcpServerDefinitions/
│   │   └── hxlCollectionSamples ✓            # four tools, three resources
│   ├── externalClientApps/ + extlClntApp*/ ✓ # hxlCollectionMcp: PKCE, scopes MCP and RefreshToken; in .forceignore, deployed by setup.mjs where the org still accepts it
│   └── permissionsets/
│       └── HXL_Collection_Samples ✓
├── agent/                                    # third package directory - its permission set deploys after the publish
│   ├── aiAuthoringBundles/HXL_Samples_Assistant/ ✓
│   └── permissionsets/HXL_Samples_Assistant_Access ✓
├── config/
│   └── project-scratch-def.json ✓            # hxlEnabled + Agentforce settings
├── scripts/
│   ├── apex/seed-samples.apex ✓              # sample accounts and opportunities, safe to run again
│   ├── generate-view-types.mjs ✓             # the three Lightning types per view from the widget schema; --check for CI
│   ├── setup.mjs + setup.test.mjs ✓          # org check → HXL → deploy → permission sets → data → Trusted URL → agent → MCP server → sign-in app; safe to run again
│   ├── new-tool.mjs                          # writes a tool's class, test and server entry for a chosen view
│   ├── check-readmes.mjs                     # like the LWC collection
│   └── docs/generate.mjs                     # READMEs + screenshots → docs/widgets/*.md
├── docs/
│   ├── index.md
│   ├── contract.md                           # the contract, user-facing
│   ├── channels.md                           # MCP vs Agentforce wiring, waits, troubleshooting
│   ├── verified.md                           # what each release was checked on
│   └── widgets/                              # generated
├── images/widgets/<widget>/                  # claude-light.png, claude-dark.png, agentforce.png, empty.png
├── .github/
│   ├── workflows/ci.yml                      # see CI below
│   ├── workflows/docs.yml
│   ├── dependabot.yml
│   └── ISSUE_TEMPLATE/new_widget.yml
├── sfdx-project.json ✓                       # packageDirectories: force-app (default), samples, agent
├── package.json ✓                            # npm run setup, types:check, test:scripts - no dependencies yet
├── CLAUDE.md
├── CONTRIBUTING.md                           # what a public widget ships (below)
└── README.md
```

`force-app` deploys without an MCP server, an External Client App, an agent or sample data. Teams take `force-app` and write their own tools; `samples/` and `agent/` are the demo and the end-to-end test.

### What a public widget ships

1. The widget bundle with a `README.md` (`**Type:** Widget`), bound only to its view.
2. Three Lightning types: Agentforce, MCP envelope, MCP response.
3. A sample tool in `samples/` with tests: two users, empty result, unknown input, every optional field empty.
4. Its entry in the samples' MCP server definition, with a description that asks for exactly one request per call, and an action in the sample agent that sets `has_result` (see [Spike results](#spike-results)).
5. Screenshots: Claude light, Claude dark, Agentforce panel, empty state - `mcp-try render` and the panel.
6. A green `hxl-check` and the release it was verified on, in `docs/verified.md`.

### CI

Built from the [Salesforce DevOps Starter Kit](https://github.com/svierk/salesforce-devops-starter-kit), like the LWC collection. HXL needs `hxlEnabled` before any widget deploys, and the scratch org definition does that - so the kit's **Scratch Org CI** reusable workflow covers the whole chain without a custom step:

| Job                                                                                                                  | From the kit                                                                                                                                                                               | HXL specifics                                                                                                                                                                                                          |
| -------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Static checks (also for forks, no secrets)                                                                           | `get-node-version`, `sfdx-code-review` (Prettier, ESLint off, Code Analyzer with `code-analyzer.yml`)                                                                                      | plus three script steps: `hxl-check --errors-only` (from the HXL Hero release, pinned like an action), `npm run types:check` and `npm run test:scripts` - the only hand-written steps                                  |
| Scratch org CI (pull requests from the repo except Dependabot, manual runs; `Org Checks` reports it for the ruleset) | reusable `scratch-org-ci.yml` → `sfdx-create-scratch-org`, `sfdx-deploy`, `sfdx-assign-permissions`, `sfdx-apex-execute`, `sfdx-agent-deploy`, `sfdx-run-tests`, `sfdx-delete-scratch-org` | `definition-file: config/project-scratch-def.json`, `permission-sets: HXL_Collection_User, HXL_Collection_Samples`, `apex-file-path: ./scripts/apex/seed-samples.apex`, `agent-post-publish-dir: agent/permissionsets` |
| Docs                                                                                                                 | `docs.yml` as in the LWC collection                                                                                                                                                        | -                                                                                                                                                                                                                      |

Settled when the repository was set up (kit v1.9.0):

- `scratch-org-ci.yml` takes a list in `source-dir`: `force-app,samples,agent/aiAuthoringBundles` in one deploy, which the Metadata API orders.
- `sfdx-agent-deploy` publishes an authoring bundle by its API name, which the CLI finds only in a package directory - so `agent` is the third one. Its permission set comes in through `agent-post-publish-dir: agent/permissionsets`, outside `source-dir`. A plain deploy of the whole project would deploy that permission set before the agent exists; `npm run setup` is the way to install.
- The Code Analyzer keeps `AvoidGlobalModifier` at Low: the tools and the `HxlView` types are `global` because Lightning types resolve them across namespaces.
- CI does not activate the MCP server (`McpServerAccess`) - Apex tests and the agent need no active server, and an org opened to MCP clients is not needed in CI.
- Dev Hub: the personal Dev Hub behind the LWC collection's org, with its JWT secrets. Its connected app was migrated to an external client app, which the scratch org signup can't replicate - without `signup-connected-app: PlatformCLI` the org is created, but the CLI can't log in to it (`External client app is not installed in this org`), and the org blocks one of the Dev Hub's five active scratch orgs until it expires. Kit v1.9.0 added the input for this.
- The CLI publishes an authoring bundle only from the default package directory; since kit v1.9.0 (`sfdx-agent-deploy` v1.1.1) the agent publishes from `agent/` as well.

### Commits

Conventional Commits with a lowercase scope, as in every svierk repository: `feat(widgets): add hxl item list widget`, `feat(contract): add HxlView.Card`, `feat(samples): ...`, `fix(types): ...`, `chore(ci): ...`, `docs(readme): ...`. Releases `v0.x` while HXL is beta.

## The view-model contract

### Rules

| Rule                                                                                                                                                                     | Because                                                                                                                                                                                                                                                |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **No formulas over values.** Widgets show `{!$attrs.x}` and `{!$item.x}` as they are. Numbers, money, dates and plurals arrive as text, formatted in Apex (`HxlFormat`). | A formula that fails - `FORMATNUMBER(x) & ' points'`, `TEXT()` of an empty value even in an untaken `IF` branch - fails the whole tool call after Apex committed **[verified, Polyglot Arcade]**. `FORMATNUMBER` also formats differently per channel. |
| **Conditions are Boolean flags, combined only with `AND` / `NOT`.** `hasItems`, `hasMessage`, `isPrimary`, ... are set by the builders and never null.                   | `meta.if` needs a real boolean. `AND`/`NOT` over flags, also inside a `forEach`, render in the MCP renderer **[verified, spike]**.                                                                                                                     |
| **No nulls leave Apex.** Field initialisers set strings to `''`, booleans to `false`, lists to empty.                                                                    | Empty strings in hidden branches (an action's unused `url`) caused no failure **[verified, spike]**.                                                                                                                                                   |
| **One output, `view`.** Every result class has exactly one `@InvocableVariable`.                                                                                         | Agentforce binds a type to one output; the MCP response type then has one property, the same for every tool.                                                                                                                                           |
| **Plain data in views, logic in builders.** Fields are `@AuraEnabled`; builder methods return `this`.                                                                    | Constructors and methods on the view classes leave the describe and the types alone **[verified, spike]**.                                                                                                                                             |
| **Links come from Apex, never from widget JSON.** `HxlView.openLink(label, url)`, `HxlView.openRecord(label, id)` - absolute URLs.                                       | URLs belong to the org's configuration. Agentforce keeps them only for hosts with a Trusted URL - see [Q3](#open-questions).                                                                                                                           |
| **Headings fixed per role:** `h3` title, `h4` rank and key figures, `h5` row values.                                                                                     | `h1`/`h2` take over the Agentforce panel **[verified, Polyglot Arcade]**.                                                                                                                                                                              |
| **Additive within a major version.** New optional fields only; renaming or removing a field is a major release.                                                          | Every renderer, schema and team tool binds to the field names.                                                                                                                                                                                         |

### Apex

[`HxlView.cls`](force-app/main/default/classes/HxlView.cls) holds every view as an inner class, so all type references use the `c__HxlView$<Inner>` form. It has three views - `ItemList` (with `Item`), `Card` (with `Field`) and `Stats` (with `Stat`) - each with its `…Result`, plus the shared `Action`. The list's builders:

```apex
new HxlView.ItemList('Top accounts')        // title
  .asRanking()                              // numbers the items 1, 2, 3
  .withBadge('Retail')
  .withSubtitle('By annual revenue')
  .add(new HxlView.Item('Northwind Traders')  // title + initials for the avatar
    .withSubtitle('Retail · Seattle')
    .withValue(HxlFormat.money(48200000))   // "EUR 48,2M" in the user's locale
    .withBadge('Key account'))
  .whenEmpty('No accounts with an annual revenue in Retail.')
  .withError('...')                         // error callout instead of info
  .addAction(HxlView.sendMessage('Open opportunities', 'Show the open opportunities closing next.').asPrimary())
  .addAction(HxlView.openLink('Open report', url));   // at most one primary: the builder enforces it
```

The other two follow the same pattern:

```apex
new HxlView.Card('Northwind Traders')       // title + initials
  .withBadge('Customer - Direct').withSubtitle('Seattle, USA')
  .addField('Annual revenue', HxlFormat.money(48200000))
  .addField('Owner', null)                  // an empty value shows as a dash
  .addAction(HxlView.openRecord('Open in Salesforce', accountId));

new HxlView.Stats('Pipeline').withCaption('All industries · 2026')
  .add(new HxlView.Stat('Won this year', HxlFormat.money(990000))
    .withTrend('+27 % vs. last year', 1));  // 1 good news (green), -1 bad news (red), 0 neutral (muted)
```

Every view has `whenEmpty(message)` and `withError(message)`; the samples turn a `QueryException` of a user without access into `withError`, so a tool never fails for lack of rights.

### A team's tool

All a team writes for a new tool - see [`HxlSampleTopAccounts.cls`](samples/main/default/classes/HxlSampleTopAccounts.cls):

```apex
@InvocableMethod(label='Get Top Accounts' description='Ranks accounts by annual revenue, ...')
global static List<HxlView.ItemListResult> getTopAccounts(List<Request> requests) {
  List<HxlView.ItemListResult> results = new List<HxlView.ItemListResult>();
  for (Request request : requests) {
    results.add(new HxlView.ItemListResult(build(request)));   // query in USER_MODE, shape into an ItemList
  }
  return results;
}
```

plus one `<tools>` entry with `<uiResource>hxlItemList</uiResource>` in its MCP server definition (resource URI `ui://widget/lightningType/c__hxlItemListMcp`), and for Agentforce an action with `target: "apex://<Class>"` whose output `view` has `complex_data_type_name: "c__hxlItemList"`. No JSON, no types, no wrapper.

### Versioning

- The contract is `HxlView`; its version is the collection's major version. `v0.x` while HXL is beta - breaking changes allowed, listed in the release notes.
- Every release names the Salesforce release and API version it was verified on (`docs/verified.md`); a new Salesforce release gets a re-verification pass of every widget before the next tag.
- **Next: Spring '27.** Sandbox preview from 9 January 2027, production upgrades on 16 January, 6 February and 20 February 2027. Re-verify in a scratch org with `"release": "preview"` in its definition while the preview runs: `npm run setup`, every sample through `mcp-try render` (light, dark, empty) and the sample agent in the panel - then name Spring '27 in the release.
- **Channels.** README's channel table says which channels were checked, and how. ChatGPT and Slackbot are not yet; a release that verifies one updates the table.

## Spike results

Scratch org `hxl-spike` from the Dev Hub "Awesome LWC", Winter '27, API 68.0, 5 December 2026. Admin user with the three permission sets; sample data from `scripts/apex/seed-samples.apex`.

| #   | Question                                                                                             | Result                     | Evidence                                                                                                                                                           |
| --- | ---------------------------------------------------------------------------------------------------- | -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| V1  | Does the MCP renderer bind through the wrapper object, `{!$attrs.outputValues.view.items}`?          | ✅ Yes                     | `mcp-try render` of both tools, light and dark                                                                                                                     |
| V2  | Can two tools share one envelope type and one `uiResource`?                                          | ✅ Yes                     | `tools/list` shows both with `ui://widget/lightningType/c__hxlItemListMcp`; both render; `hxl-check` reports 0 findings                                            |
| V3  | Does the describe resolve `HxlView$ItemList`, and do the types accept it?                            | ✅ Yes                     | Describe of both actions: one output `view`, `apexClass: HxlView$ItemList`; response type and Apex-backed type deploy                                              |
| V4  | Do constructors, initialisers and builder methods on view classes disturb the describe or the types? | ✅ No                      | Same as V3; real results carry every initialised field                                                                                                             |
| V5  | How does the renderer treat `''`?                                                                    | ✅ Avoided by the contract | Every optional element sits behind a flag; `''` in hidden branches caused no failure. Visible empty strings were not tested.                                       |
| V6  | Same action as Agentforce output, without a wrapper?                                                 | ✅ Yes                     | Agent targets `apex://HxlSampleTopAccounts` with `c__hxlItemList`; the card renders in the Lightning panel (screenshot `agentforce.png`). See the card rule below. |
| V7  | Do `UiWidgetBundle` and `LightningTypeBundle` package in an unlocked package?                        | ➖ Dropped                 | Decided 5 December 2026: no package - the collection installs by deploy, like the LWC collection                                                                   |

Also seen, with `Card` and `Stats` (same day):

- Describes resolve `HxlView$Card` and `HxlView$Stats`; both render through their shared types in light, dark and the empty state; the agent (version 4, four actions, `has_result` pattern) showed a card on 12 of 12 turns.
- 39 Apex tests pass; coverage 100 % for every class, and `HxlView`/`HxlFormat` reach 100 % with the collection's own tests alone. A user with the Minimum Access profile gets an error view from every sample.
- Colours from data work without formulas: three `tile/text` elements behind `isPositive`, `isNegative` and `isNeutral`, with `color` `success`, `error` and `muted`.

From the first spike:

- The empty state renders as an info callout; a bundled call (two `inputs`) shows "Couldn't render a rich UI", as known - the tool descriptions ask for one request per call.
- `HxlFormat.money` and `day` format in the running user's locale (`EUR 48,2M`, `12.12.2026` for the scratch org's admin).
- `tile/avatar` with `shape: square` fits accounts and records (the org's schema: square for objects and organisations).
- **Agentforce shows the card only when the model calls `__show_tool_results__`.** With a plain instruction, a follow-up sent by a card's button was answered in text in the panel, and 1 of 9 preview turns had no card. A flag `has_result` - reset in `before_reasoning`, set by every action, the actions `available when` it is false, and an `else` instruction that only says "show the result now" - gave 15 of 15 turns with exactly one action and one card (agent version 3). Every sample agent of the collection uses this pattern; `docs/channels.md` documents it for teams.
- The panel renders the `h3` title noticeably larger than Claude does; acceptable for the list, to look at again for `Card` and `Stats`.
- `mcp-try.mjs login` writes `.mcp-token.json` into the current directory - run it from the workspace, not the repository (feedback for the HXL Hero skill).

## Setting up an org

```bash
npm run setup -- --target-org hxl --scratch --dev-hub "<Dev Hub>" --activate   # new scratch org
npm run setup -- --target-org <alias> [--enable-hxl] [--activate]                # existing sandbox or Developer Edition
```

The script refuses production orgs and never changes the default org. Org-wide changes are opt-in or named in its output: `--enable-hxl` accepts the beta terms, `--activate` opens the org to MCP clients, and the Trusted URL for My Domain is created unless `--skip-trusted-url`. It publishes the agent only when its script differs from the newest published version (`AiAuthoringBundle` `<Agent>_<N>`), and activates only an inactive newest version. Verified against `hxl-spike`: a first run created the Trusted URL; a second run changed nothing. A first run against a new scratch org (`--scratch --dev-hub <Dev Hub> --days 1 --activate`) went through every step in one pass, from creating the org to the activated MCP server, and exited 0.

## Open questions

- **Q2 - Starter set.** `ItemList`, `Card` and `Stats` exist - the v0.1 set. Candidates for v0.2: `Table`, `Progress`/status, `Choice` (turn-based, from Four in a Row - needs the state-on-server pattern and a step number). From the HXL guide's references (December 2026):
  - `Table` maps onto `tile/table`. Its column types format numbers, currencies, percentages and dates in the renderer - against the rule "no formulas over values, format in Apex" unless the renderer's locale proves right in every channel (`FORMATNUMBER` did not). The safe start: text columns filled by `HxlFormat`. A cell holds a number or a text of up to 255 characters.
  - `Progress` maps onto `tile/progress` (bar or ring).
  - Pictures (a photo on `Card`, a logo on `Item`) need a public host with a Trusted URL and PNG, JPEG, GIF or WebP - Salesforce files and links into the org need sign-in and do not render. Until then the avatars stay initials.
  - Only components the reference lists as GA or Beta; Developer Preview components (the playground shows more) stay out of the collection.
- ~~Q3 - Links per channel~~ - **resolved by a Trusted URL** (link probe, 5 December 2026). Agentforce replaces every absolute link in an action's output with `URL_Redacted` unless a Trusted URL (`CspTrustedSite`) covers its host; MCP clients receive links unchanged. Probed with the same action in both channels:

  | Link in the output                                        | MCP                     | Agentforce, no Trusted URL | Agentforce, Trusted URL for the host              |
  | --------------------------------------------------------- | ----------------------- | -------------------------- | ------------------------------------------------- |
  | `https://<org>.my.salesforce.com/lightning/r/<Id>/view`   | ✅                      | ❌ `URL_Redacted`          | ✅                                                |
  | `https://<org>.lightning.force.com/lightning/r/<Id>/view` | ✅                      | ❌ `URL_Redacted`          | ✅ only with its own entry - matching is per host |
  | `/lightning/r/<Id>/view`                                  | ❌ no host for a client | ✅                         | ✅                                                |

  The HXL guide adds that a Trusted URL also makes Salesforce provision the MCP server's Content Security Policy for the host - documented for images, not checked for this entry, whose CSP directives are all off. Verify both channels again when a view gets pictures from My Domain.

  Telling the channels apart in Apex does not work: `System.Request.getCurrent().getQuiddity()` is `INVOCABLE_ACTION` in both. **Decision:** `HxlView.openRecord` keeps the absolute My Domain URL, and the Agentforce channel needs one Trusted URL for the org's My Domain, with every CSP directive off (it only marks the host as trusted). The endpoint differs per org, so `scripts/setup.mjs` creates it from `URL.getOrgDomainUrl()` rather than shipping it as metadata; `docs/channels.md` documents it for teams. This also explains Polyglot Arcade's `.salesforce.app` link that survived: that org has a Trusted URL for `https://*.salesforce.app`.

- **Q4 - CI inputs.** The two `[verify]` points in [CI](#ci).
- **Q5 - HXL Hero integration.** The skill gets a "reuse first" step that offers a collection view before it builds a chain by hand. `hxl-check` already accepts shared envelope types.
- ~~Q6 - Packaging~~ - decided: deploy-only like the LWC collection; no unlocked package. Salesforce says it is working on making widgets and MCP server definitions packageable for partners (Partners Guide, September 2026) - look at it again when that ships.
- **Q7 - Playground links.** The HXL Playground (`headlessexperiencelayer.com`, `#widget/local`) shares a widget as a link that carries its whole definition. A link per widget in its README, with mock data from a sample, would let people try a widget without an org - to decide once the docs site exists.
