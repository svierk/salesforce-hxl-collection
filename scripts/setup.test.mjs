import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  isProduction,
  latestBundle,
  parseArgs,
  rejectsMcpScope,
  sameAgentScript,
  serverUrl,
  trustedUrlXml,
  versionToActivate
} from './setup.mjs';

test('production is neither sandbox, scratch nor Developer Edition', () => {
  assert.equal(
    isProduction({ IsSandbox: false, TrialExpirationDate: null, OrganizationType: 'Enterprise Edition' }),
    true
  );
  assert.equal(
    isProduction({ IsSandbox: true, TrialExpirationDate: null, OrganizationType: 'Enterprise Edition' }),
    false
  );
  assert.equal(
    isProduction({ IsSandbox: true, TrialExpirationDate: '2026-12-12', OrganizationType: 'Developer Edition' }),
    false
  );
  assert.equal(
    isProduction({ IsSandbox: false, TrialExpirationDate: '2027-01-01', OrganizationType: 'Enterprise Edition' }),
    false
  );
  assert.equal(
    isProduction({ IsSandbox: false, TrialExpirationDate: null, OrganizationType: 'Developer Edition' }),
    false
  );
});

test("server URL contains the org's My Domain", () => {
  const base = 'https://api.salesforce.com/platform/mcp/v1/d';
  const url = (host) => serverUrl('s', `https://${host}.my.salesforce.com`);
  assert.equal(url('acme-dev-ed.scratch'), `${base}/acme-dev-ed/scratch/custom/s`);
  assert.equal(url('acme--qa.sandbox'), `${base}/acme--qa/sandbox/custom/s`);
  assert.equal(url('acme-dev-ed.develop'), `${base}/acme-dev-ed/develop/custom/s`);
});

test('only the rejected MCP scope is skipped, not any failed deploy', () => {
  const problem = "ExtlClntAppOauthSettings x: You can't add the MCP OAuth scope to this external client app.";
  assert.equal(rejectsMcpScope(`sf project deploy start: undefined\n    ${problem}`), true);
  assert.equal(rejectsMcpScope('sf project deploy start: The OAuth settings are missing'), false);
});

test('latest bundle is the highest version of the agent only', () => {
  const names = [
    'HXL_Samples_Assistant_2',
    'HXL_Samples_Assistant_10',
    'Other_Agent_12',
    'HXL_Samples_Assistant_Old_3'
  ];
  assert.deepEqual(latestBundle(names, 'HXL_Samples_Assistant'), { name: 'HXL_Samples_Assistant_10', version: 10 });
  assert.equal(latestBundle(['Other_Agent_1'], 'HXL_Samples_Assistant'), undefined);
});

test('agent scripts compare without trailing whitespace', () => {
  assert.equal(sameAgentScript('a:\n    b  \n', 'a:\r\n    b'), true);
  assert.equal(sameAgentScript('a:\n    b\n', 'a:\n    c\n'), false);
});

test('only an inactive newest version is activated', () => {
  assert.equal(versionToActivate([]), undefined);
  assert.equal(
    versionToActivate([
      { VersionNumber: 1, Status: 'Inactive' },
      { VersionNumber: 2, Status: 'Active' }
    ]),
    undefined
  );
  assert.equal(
    versionToActivate([
      { VersionNumber: 2, Status: 'Inactive' },
      { VersionNumber: 1, Status: 'Active' }
    ]),
    2
  );
});

test('trusted URL opens no CSP directive', () => {
  const xml = trustedUrlXml('https://example.my.salesforce.com');
  assert.match(xml, /<endpointUrl>https:\/\/example\.my\.salesforce\.com<\/endpointUrl>/);
  assert.doesNotMatch(xml, /isApplicableTo\w+>true/);
  assert.match(xml, /<isActive>true<\/isActive>/);
});

test('arguments', () => {
  const args = parseArgs(['--target-org', 'hxl', '--scratch', '--dev-hub', 'Hub', '--activate', '--days', '3']);
  assert.equal(args.targetOrg, 'hxl');
  assert.equal(args.scratch, true);
  assert.equal(args.devHub, 'Hub');
  assert.equal(args.activate, true);
  assert.equal(args.days, 3);
  assert.equal(args.enableHxl, false);
  assert.equal(parseArgs(['-o', 'x']).targetOrg, 'x');
});
