#!/usr/bin/env node
// Sets up an org for the Salesforce HXL Collection and its samples - safe to
// run again: every step checks the org first and only changes what is missing.
//
//   node scripts/setup.mjs --target-org <alias> [options]
//   node scripts/setup.mjs --target-org <alias> --scratch --dev-hub <hub> [--days 7]
//
// Steps: org check → HXL on → deploy collection and samples → permission sets
// → sample data → Trusted URL for My Domain → agent → MCP server → sign-in app
// → summary.
//
// Options:
//   --scratch             create the scratch org <alias> from config/project-scratch-def.json if it does not exist
//   --dev-hub <alias>     Dev Hub for --scratch
//   --days <n>            scratch org duration, default 7
//   --enable-hxl          turn HXL on where it is off (accepts the beta terms for the org)
//   --activate            activate the MCP server (opens the org to MCP clients)
//   --skip-data           no sample data
//   --skip-trusted-url    no Trusted URL (record links then break in the Agentforce panel)
//   --skip-agent          no sample agent
//
// Never runs against a production org, and never changes the default org.

import { execFileSync } from 'node:child_process';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const AGENT = 'HXL_Samples_Assistant';
const SERVER = 'hxlCollectionSamples';
const OAUTH_SETTINGS = 'hxlCollectionMcp_glbloauth';
const SIGN_IN_FOLDERS = [
  'externalClientApps',
  'extlClntAppGlobalOauthSets',
  'extlClntAppOauthPolicies',
  'extlClntAppOauthSettings',
  'extlClntAppPolicies'
];
const TRUSTED_URL = 'HxlCollection_MyDomain';
const PERMISSION_SETS = ['HXL_Collection_User', 'HXL_Collection_Samples'];
const AGENT_PERMISSION_SET = 'HXL_Samples_Assistant_Access';

// ------------------------------------------------------------- the decisions

export function parseArgs(argv) {
  const value = (...names) => {
    const at = argv.findIndex((a) => names.includes(a));
    return at >= 0 ? argv[at + 1] : undefined;
  };
  return {
    targetOrg: value('--target-org', '-o'),
    scratch: argv.includes('--scratch'),
    devHub: value('--dev-hub', '-v'),
    days: Number(value('--days') ?? 7),
    enableHxl: argv.includes('--enable-hxl'),
    activate: argv.includes('--activate'),
    skipData: argv.includes('--skip-data'),
    skipTrustedUrl: argv.includes('--skip-trusted-url'),
    skipAgent: argv.includes('--skip-agent')
  };
}

/** Production: neither a sandbox nor a scratch or trial org (those expire) nor a Developer Edition. */
export function isProduction(org) {
  return !org.IsSandbox && !org.TrialExpirationDate && org.OrganizationType !== 'Developer Edition';
}

/** The URL contains the org's My Domain: the host without .my.salesforce.com, with dots as slashes. */
export function serverUrl(name, instanceUrl) {
  const myDomain = new URL(instanceUrl).hostname.replace(/\.my\.salesforce\.com$/, '').replaceAll('.', '/');
  return `https://api.salesforce.com/platform/mcp/v1/d/${myDomain}/custom/${name}`;
}

/** Orgs accept no new External Client App with the MCP scope since December 2026. */
export function rejectsMcpScope(message) {
  return message.includes('MCP OAuth scope');
}

/** The newest published version of an agent among the org's AiAuthoringBundle names (<Agent>_<N>). */
export function latestBundle(names, agent) {
  let best;
  for (const name of names) {
    const match = name.match(new RegExp(`^${agent}_(\\d+)$`));
    if (match && (!best || Number(match[1]) > best.version)) best = { name, version: Number(match[1]) };
  }
  return best;
}

/** Agent Script compared without trailing whitespace - publish rewrites line ends and the last newline. */
export function sameAgentScript(a, b) {
  const normalize = (text) =>
    text
      .replace(/\r\n/g, '\n')
      .split('\n')
      .map((line) => line.trimEnd())
      .join('\n')
      .trim();
  return normalize(a) === normalize(b);
}

/** The version to activate: the newest, unless it is active already. */
export function versionToActivate(versions) {
  if (!versions.length) return undefined;
  const newest = versions.reduce((a, b) => (b.VersionNumber > a.VersionNumber ? b : a));
  return newest.Status === 'Active' ? undefined : newest.VersionNumber;
}

export function trustedUrlXml(endpointUrl) {
  return `<?xml version="1.0" encoding="UTF-8" ?>
<CspTrustedSite xmlns="http://soap.sforce.com/2006/04/metadata">
    <canAccessCamera>false</canAccessCamera>
    <canAccessMicrophone>false</canAccessMicrophone>
    <context>All</context>
    <description>Keeps record links of the HXL Collection's widgets in Agentforce output - without it the panel shows URL_Redacted. Opens no CSP directive in Lightning.</description>
    <endpointUrl>${endpointUrl}</endpointUrl>
    <isActive>true</isActive>
    <isApplicableToConnectSrc>false</isApplicableToConnectSrc>
    <isApplicableToFontSrc>false</isApplicableToFontSrc>
    <isApplicableToFrameSrc>false</isApplicableToFrameSrc>
    <isApplicableToImgSrc>false</isApplicableToImgSrc>
    <isApplicableToMediaSrc>false</isApplicableToMediaSrc>
    <isApplicableToStyleSrc>false</isApplicableToStyleSrc>
</CspTrustedSite>
`;
}

// ------------------------------------------------------------------ the org

class SetupError extends Error {}

function sf(args, { cwd = ROOT, allowFailure = false } = {}) {
  let out;
  try {
    out = execFileSync('sf', [...args, '--json'], {
      cwd,
      encoding: 'utf8',
      maxBuffer: 64 * 1024 * 1024,
      stdio: ['ignore', 'pipe', 'ignore']
    });
  } catch (error) {
    out = error.stdout;
  }
  let parsed;
  try {
    parsed = JSON.parse(out);
  } catch {
    throw new SetupError(`sf ${args.slice(0, 3).join(' ')} returned no JSON`);
  }
  if (parsed.status !== 0 && !allowFailure) {
    const failures = parsed.result?.details?.componentFailures ?? parsed.data?.details?.componentFailures;
    const detail = []
      .concat(failures ?? [])
      .map((f) => `\n    ${f.componentType} ${f.fullName}: ${f.problem}`)
      .join('');
    throw new SetupError(`sf ${args.slice(0, 3).join(' ')}: ${parsed.message ?? parsed.name}${detail}`);
  }
  return parsed;
}

const query = (soql, org, tooling = false) =>
  sf(['data', 'query', '--query', soql, '--target-org', org, ...(tooling ? ['--use-tooling-api'] : [])]).result.records;

/** A throwaway SFDX project outside the repository, for deploys of generated metadata and agent publishing. */
function tempProject(prefix) {
  const dir = mkdtempSync(join(tmpdir(), prefix));
  const project = JSON.parse(readFileSync(join(ROOT, 'sfdx-project.json'), 'utf8'));
  project.packageDirectories = [{ path: 'force-app', default: true }];
  writeFileSync(join(dir, 'sfdx-project.json'), JSON.stringify(project, null, 2));
  mkdirSync(join(dir, 'force-app', 'main', 'default'), { recursive: true });
  return dir;
}

function findFile(dir, suffix) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) {
      const found = findFile(path, suffix);
      if (found) return found;
    } else if (entry.name.endsWith(suffix)) return path;
  }
  return undefined;
}

function step(label, fn) {
  process.stdout.write(`→ ${label} ... `);
  const result = fn();
  console.log(result ?? 'done');
  return result;
}

function deploy(dir, org, cwd = ROOT) {
  sf(['project', 'deploy', 'start', '--source-dir', dir, '--target-org', org, '--ignore-conflicts', '--wait', '30'], {
    cwd
  });
}

function main(argv) {
  const args = parseArgs(argv);
  if (!args.targetOrg) {
    console.error('Usage: node scripts/setup.mjs --target-org <alias> [--scratch --dev-hub <hub>] [--activate] ...');
    process.exit(2);
  }

  // 1. The org: create it if asked, then refuse production.
  if (args.scratch) {
    step(`scratch org ${args.targetOrg}`, () => {
      if (sf(['org', 'display', '--target-org', args.targetOrg], { allowFailure: true }).status === 0) return 'exists';
      if (!args.devHub) throw new SetupError('--scratch needs --dev-hub <alias>');
      sf([
        'org',
        'create',
        'scratch',
        '--definition-file',
        'config/project-scratch-def.json',
        '--alias',
        args.targetOrg,
        '--target-dev-hub',
        args.devHub,
        '--duration-days',
        String(args.days),
        '--wait',
        '30'
      ]);
      return 'created';
    });
  }
  const display = sf(['org', 'display', '--target-org', args.targetOrg]).result;
  const org = display.username;
  const [orgInfo] = query('SELECT IsSandbox, OrganizationType, TrialExpirationDate FROM Organization', org);
  if (isProduction(orgInfo)) {
    throw new SetupError(
      `${args.targetOrg} is a production org. Production gets the collection through the team's pipeline.`
    );
  }
  console.log(
    `Setting up ${args.targetOrg} (${orgInfo.OrganizationType}${orgInfo.IsSandbox ? ', sandbox or scratch' : ''})`
  );

  // 2. HXL on - before anything with a widget is deployed.
  const types = () =>
    sf(['org', 'list', 'metadata-types', '--target-org', org]).result.metadataObjects.map((t) => t.xmlName);
  let metadataTypes = types();
  step('Headless Experience Layer', () => {
    if (metadataTypes.includes('UiWidgetBundle')) return 'on';
    if (!args.enableHxl) {
      throw new SetupError(
        'HXL is off. Run again with --enable-hxl to turn it on - it accepts the beta terms for the org.'
      );
    }
    const dir = tempProject('hxl-settings-');
    try {
      mkdirSync(join(dir, 'force-app', 'main', 'default', 'settings'), { recursive: true });
      writeFileSync(
        join(dir, 'force-app', 'main', 'default', 'settings', 'UiWidget.settings-meta.xml'),
        '<?xml version="1.0" encoding="UTF-8" ?>\n<UiWidgetSettings xmlns="http://soap.sforce.com/2006/04/metadata">\n    <hxlEnabled>true</hxlEnabled>\n</UiWidgetSettings>\n'
      );
      deploy('force-app', org, dir);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
    metadataTypes = types();
    return 'turned on';
  });

  // 3. The collection, then the samples.
  step('deploy force-app (collection)', () => deploy('force-app', org));
  step('deploy samples', () => deploy('samples', org));

  // 4. Permission sets of the running user.
  const assignMissing = (names) => {
    const [{ Id: userId }] = query(`SELECT Id FROM User WHERE Username = '${org}'`, org);
    const assigned = new Set(
      query(
        `SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId = '${userId}' AND PermissionSet.Name IN ('${names.join("','")}')`,
        org
      ).map((r) => r.PermissionSet.Name)
    );
    const missing = names.filter((n) => !assigned.has(n));
    if (!missing.length) return 'assigned already';
    sf(['org', 'assign', 'permset', ...missing.flatMap((n) => ['--name', n]), '--target-org', org]);
    return `assigned ${missing.join(', ')}`;
  };
  step('permission sets', () => assignMissing(PERMISSION_SETS));

  // 5. Sample data - the script itself skips what exists.
  if (!args.skipData) {
    step('sample data', () => {
      const result = sf(['apex', 'run', '--file', 'scripts/apex/seed-samples.apex', '--target-org', org]).result;
      if (!result.success)
        throw new SetupError(`seed-samples.apex: ${result.compileProblem || result.exceptionMessage}`);
    });
  }

  // 6. Trusted URL for My Domain - keeps record links in Agentforce output.
  //    Its CSP directives stay off. The HXL guide adds that a Trusted URL also
  //    makes Salesforce provision the MCP server's Content Security Policy for
  //    the host (documented for images) - not checked for this entry.
  if (!args.skipTrustedUrl) {
    step(`Trusted URL ${display.instanceUrl}`, () => {
      const existing = query(
        `SELECT EndpointUrl, IsActive FROM CspTrustedSite WHERE DeveloperName = '${TRUSTED_URL}'`,
        org,
        true
      )[0];
      if (existing?.IsActive && existing.EndpointUrl === display.instanceUrl) return 'exists';
      const dir = tempProject('hxl-trusted-url-');
      try {
        const folder = join(dir, 'force-app', 'main', 'default', 'cspTrustedSites');
        mkdirSync(folder, { recursive: true });
        writeFileSync(join(folder, `${TRUSTED_URL}.cspTrustedSite-meta.xml`), trustedUrlXml(display.instanceUrl));
        deploy('force-app', org, dir);
      } finally {
        rmSync(dir, { recursive: true, force: true });
      }
      return existing ? 'updated' : 'created';
    });
  }

  // 7. The sample agent - published from a temporary project, only when its script changed.
  if (!args.skipAgent) {
    if (!metadataTypes.includes('AiAuthoringBundle')) {
      console.log('→ sample agent ... skipped: Agentforce is not enabled in this org');
    } else {
      const source = join(ROOT, 'agent', 'aiAuthoringBundles', AGENT);
      step(`publish agent ${AGENT}`, () => {
        const names = sf([
          'org',
          'list',
          'metadata',
          '--metadata-type',
          'AiAuthoringBundle',
          '--target-org',
          org
        ]).result.map((m) => m.fullName);
        const latest = latestBundle(names, AGENT);
        if (latest) {
          const dir = mkdtempSync(join(tmpdir(), 'hxl-agent-retrieve-'));
          try {
            sf(
              [
                'project',
                'retrieve',
                'start',
                '--metadata',
                `AiAuthoringBundle:${latest.name}`,
                '--target-metadata-dir',
                dir,
                '--unzip',
                '--target-org',
                org
              ],
              { cwd: dir }
            );
            const published = findFile(dir, '.agent');
            if (
              published &&
              sameAgentScript(readFileSync(published, 'utf8'), readFileSync(join(source, `${AGENT}.agent`), 'utf8'))
            ) {
              return `unchanged (version ${latest.version})`;
            }
          } finally {
            rmSync(dir, { recursive: true, force: true });
          }
        }
        const dir = tempProject('hxl-agent-publish-');
        try {
          cpSync(source, join(dir, 'force-app', 'main', 'default', 'aiAuthoringBundles', AGENT), { recursive: true });
          sf(['agent', 'publish', 'authoring-bundle', '--api-name', AGENT, '--target-org', org], { cwd: dir });
        } finally {
          rmSync(dir, { recursive: true, force: true });
        }
        return 'published';
      });
      step(`activate agent ${AGENT}`, () => {
        const versions = query(
          `SELECT VersionNumber, Status FROM BotVersion WHERE BotDefinition.DeveloperName = '${AGENT}'`,
          org
        );
        const version = versionToActivate(versions);
        if (version === undefined) return 'active already';
        sf(['agent', 'activate', '--api-name', AGENT, '--version', String(version), '--target-org', org]);
        return `version ${version} activated`;
      });
      step('deploy agent access', () => deploy('agent/permissionsets', org));
      step('agent permission set', () => assignMissing([AGENT_PERMISSION_SET]));
    }
  }

  // 8. The MCP server: activate on request, then print what a client needs.
  const [definition] = query(`SELECT Id FROM McpServerDefinition WHERE DeveloperName = '${SERVER}'`, org, true);
  const [access] = query(`SELECT Id, Active FROM McpServerAccess WHERE McpServerId = '${definition.Id}'`, org, true);
  const active = step(`MCP server ${SERVER}`, () => {
    if (access?.Active) return 'active';
    if (!args.activate) return 'not active - run again with --activate to open the org to MCP clients';
    if (access) {
      sf([
        'data',
        'update',
        'record',
        '--use-tooling-api',
        '--sobject',
        'McpServerAccess',
        '--record-id',
        access.Id,
        '--values',
        'Active=true',
        '--target-org',
        org
      ]);
    } else {
      sf([
        'data',
        'create',
        'record',
        '--use-tooling-api',
        '--sobject',
        'McpServerAccess',
        '--values',
        `DeveloperName=${SERVER} MasterLabel='${SERVER}' Active=true McpServerId=${definition.Id}`,
        '--target-org',
        org
      ]);
    }
    return 'activated';
  });

  // 9. The sign-in app. An app the org already has stays untouched - it could
  //    not be created again. The .forceignore keeps it out of the samples
  //    deploy, so it is deployed from a temporary project.
  const readClientId = () => {
    const dir = mkdtempSync(join(tmpdir(), 'hxl-eca-'));
    try {
      sf(
        [
          'project',
          'retrieve',
          'start',
          '--metadata',
          `ExtlClntAppGlobalOauthSettings:${OAUTH_SETTINGS}`,
          '--target-metadata-dir',
          dir,
          '--unzip',
          '--target-org',
          org
        ],
        { cwd: dir }
      );
      const file = findFile(dir, '.ecaGlblOauth');
      return file && readFileSync(file, 'utf8').match(/<consumerKey>\s*([^<\s]+)\s*<\/consumerKey>/)?.[1];
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  };
  let clientId = readClientId();
  let signIn = true;
  step('sign-in app for MCP clients', () => {
    if (clientId) return 'exists';
    const dir = tempProject('hxl-signin-');
    try {
      for (const folder of SIGN_IN_FOLDERS) {
        cpSync(join(ROOT, 'samples', 'main', 'default', folder), join(dir, 'force-app', 'main', 'default', folder), {
          recursive: true
        });
      }
      deploy('force-app', org, dir);
    } catch (error) {
      if (!(error instanceof SetupError) || !rejectsMcpScope(error.message)) throw error;
      signIn = false;
      return 'not created - this org accepts no new External Client App with the MCP scope';
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
    clientId = readClientId();
    return 'created';
  });

  console.log(`
Ready: ${args.targetOrg}
  MCP server:       ${serverUrl(SERVER, display.instanceUrl)}${active === 'active' || active === 'activated' ? '' : '  (not active)'}
  OAuth client ID:  ${signIn ? (clientId ?? '(not readable - see External Client App Manager)') : 'none - register the client as an agent, see "Connect Claude" in the README'}
  Agentforce:       open the org and ask the ${AGENT.replaceAll('_', ' ')} for "Top accounts in Retail"${signIn ? '\nA new External Client App can take up to 30 minutes before sign-in works.' : ''}`);
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    main(process.argv.slice(2));
  } catch (error) {
    console.log('');
    console.error(error instanceof SetupError ? `✗ ${error.message}` : error);
    process.exit(1);
  }
}
