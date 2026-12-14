// Static checks for backstage/. Run: npm ci && npm run validate
// docs/decisions/backstage.md lists what this proves and what it does not.
// It renders with nunjitsu, the engine the scaffolder uses, but not with the
// scaffolder itself: no Backstage instance is involved.
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import Ajv from 'ajv';
import { createTemplateRenderer } from 'nunjitsu';
import YAML from 'yaml';

// Upstream release the schemas and action sources are read from.
const BACKSTAGE_TAG = 'v1.57.4';
const RAW = `https://raw.githubusercontent.com/backstage/backstage/${BACKSTAGE_TAG}`;
const UPSTREAM = {
  schemas: [
    'packages/catalog-model/src/schema/Entity.schema.json',
    'packages/catalog-model/src/schema/EntityMeta.schema.json',
    'packages/catalog-model/src/schema/shared/common.schema.json',
    'packages/catalog-model/src/schema/kinds/Location.v1alpha1.schema.json',
    'packages/catalog-model/src/schema/kinds/System.v1alpha1.schema.json',
    'packages/catalog-model/src/schema/kinds/Resource.v1alpha1.schema.json',
    'packages/catalog-model/src/schema/kinds/Group.v1alpha1.schema.json',
    'plugins/scaffolder-common/src/Template.v1beta3.schema.json',
  ],
  actions: {
    'fetch:template':
      'plugins/scaffolder-backend/src/scaffolder/actions/builtin/fetch/template.ts',
    'publish:github:pull-request':
      'plugins/scaffolder-backend-module-github/src/actions/githubPullRequest.ts',
  },
};
const KIND_SCHEMA = {
  Location: 'LocationV1alpha1',
  System: 'SystemV1alpha1',
  Resource: 'ResourceV1alpha1',
  Group: 'GroupV1alpha1',
  Template: 'TemplateV1beta3',
};
const APPS = 'gitops/overlays/aks-lab-dev-we-01/apps';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const repo = path.resolve(root, '..');
const cache = path.join(here, '.cache', BACKSTAGE_TAG);
const failures = [];
const notes = [];
let checks = 0;
const check = (ok, message) => {
  checks += 1;
  if (!ok) failures.push(message);
};

async function upstream(file) {
  const target = path.join(cache, file);
  if (!fs.existsSync(target)) {
    const response = await fetch(`${RAW}/${file}`);
    if (!response.ok) throw new Error(`${response.status} for ${RAW}/${file}`);
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.writeFileSync(target, await response.text());
  }
  return fs.readFileSync(target, 'utf8');
}

// The actions declare their inputs as `name: z => z.<type>(...)`; optional
// ones end in `.optional()`. Read names and required flags from the source.
function actionInputs(source) {
  const start = source.indexOf('input: {');
  const end = source.indexOf('output: {', start);
  const input = source.slice(start, end > 0 ? end : source.indexOf('handler', start));
  const parts = input.split(/^ {8}(\w+): z =>/m).slice(1);
  const result = {};
  for (let i = 0; i < parts.length; i += 2) {
    result[parts[i]] = { required: !parts[i + 1].includes('.optional()') };
  }
  return result;
}

function readEntities(file) {
  return YAML.parseAllDocuments(fs.readFileSync(file, 'utf8')).map(doc => {
    check(doc.errors.length === 0, `${file}: ${doc.errors.join('; ')}`);
    return doc.toJS();
  });
}

function walkStrings(value, visit) {
  if (typeof value === 'string') visit(value);
  else if (Array.isArray(value)) value.forEach(v => walkStrings(v, visit));
  else if (value && typeof value === 'object')
    Object.values(value).forEach(v => walkStrings(v, visit));
}

function renderDeep(renderer, value, context) {
  if (typeof value === 'string') return renderer.renderValue(value, context);
  if (Array.isArray(value)) return value.map(v => renderDeep(renderer, v, context));
  if (value && typeof value === 'object')
    return Object.fromEntries(
      Object.entries(value).map(([k, v]) => [k, renderDeep(renderer, v, context)]),
    );
  return value;
}

// Calls visit(name, schema) for every form field, including conditional ones.
function walkProperties(node, visit) {
  if (Array.isArray(node)) node.forEach(n => walkProperties(n, visit));
  else if (node && typeof node === 'object') {
    for (const [key, value] of Object.entries(node)) {
      if (key === 'properties')
        for (const [name, schema] of Object.entries(value)) visit(name, schema);
      walkProperties(value, visit);
    }
  }
}

function listFiles(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry => {
    const full = path.join(dir, entry.name);
    return entry.isDirectory() ? listFiles(full) : [full];
  });
}

// --- 1. Catalog entities against the upstream JSON schemas -----------------
const ajv = new Ajv({ strict: false, allErrors: true });
for (const file of UPSTREAM.schemas) ajv.addSchema(JSON.parse(await upstream(file)));

const location = readEntities(path.join(root, 'catalog-info.yaml'))[0];
const entities = [{ file: 'catalog-info.yaml', entity: location }];
for (const target of location.spec.targets) {
  const file = path.join(root, target);
  check(fs.existsSync(file), `Location target ${target} does not exist`);
  if (!fs.existsSync(file)) continue;
  for (const entity of readEntities(file)) entities.push({ file: target, entity });
}
const listed = new Set(location.spec.targets.map(t => path.normalize(t)));
for (const file of listFiles(root)) {
  const rel = path.relative(root, file);
  const isEntityFile =
    /^catalog\/.*\.yaml$/.test(rel) || /^templates\/[^/]+\/template\.yaml$/.test(rel);
  if (isEntityFile) check(listed.has(rel), `${rel} is not a target of the Location`);
}

// Name and tag formats from packages/catalog-model/src/validation
// (KubernetesValidatorFunctions, CommonValidatorFunctions). The JSON schemas
// do not cover them.
const NAME = /^([A-Za-z0-9][-A-Za-z0-9_.]*)?[A-Za-z0-9]$/;
const TAG = /^[a-z0-9+#]+(-[a-z0-9+#]+)*$/;
const refs = new Set();
for (const { file, entity } of entities) {
  const where = `${file} ${entity.kind}/${entity.metadata?.name}`;
  const validate = ajv.getSchema(KIND_SCHEMA[entity.kind]);
  check(Boolean(validate), `${where}: no upstream schema for kind ${entity.kind}`);
  if (!validate) continue;
  check(validate(entity), `${where}: ${ajv.errorsText(validate.errors)}`);
  const { name, tags = [], links = [] } = entity.metadata;
  check(NAME.test(name) && name.length <= 63, `${where}: invalid name`);
  for (const tag of tags)
    check(TAG.test(tag) && tag.length <= 63, `${where}: invalid tag ${tag}`);
  for (const link of links)
    check(URL.canParse(link.url), `${where}: invalid link ${link.url}`);
  const ref = `${entity.kind.toLowerCase()}:default/${name}`;
  check(!refs.has(ref), `${where}: duplicate entity ${ref}`);
  refs.add(ref);
}
for (const { file, entity } of entities) {
  const owner = entity.spec?.owner;
  if (owner) check(refs.has(owner), `${file}: owner ${owner} is not in this catalog`);
  const system = entity.spec?.system;
  if (system)
    check(refs.has(`system:default/${system}`), `${file}: system ${system} is not in this catalog`);
}

// --- 2. Template steps against the upstream action sources -----------------
const actions = {};
for (const [id, file] of Object.entries(UPSTREAM.actions)) {
  const source = await upstream(file);
  check(source.includes(`id: '${id}'`), `${file} does not define action ${id}`);
  actions[id] = actionInputs(source);
  check(Object.keys(actions[id]).length > 0, `${file}: no inputs found, parser is stale`);
}
const publishOutputs = ['targetBranchName', 'remoteUrl', 'pullRequestNumber'];

const renderer = createTemplateRenderer({ allowRegexExecution: true });
const examples = JSON.parse(fs.readFileSync(path.join(here, 'examples.json'), 'utf8'));
const exampleRoot = path.join(root, 'examples');
fs.rmSync(exampleRoot, { recursive: true, force: true });
const rendered = [];

for (const { file, entity } of entities.filter(e => e.entity.kind === 'Template')) {
  const dir = path.dirname(path.join(root, file));
  const key = path.basename(dir);
  const fields = {};
  walkProperties(entity.spec.parameters, (name, schema) => {
    fields[name] = schema;
  });
  const stepIds = new Set(entity.spec.steps.map(s => s.id));

  for (const step of entity.spec.steps) {
    const known = actions[step.action];
    check(Boolean(known), `${file}: action ${step.action} was not checked upstream`);
    if (!known) continue;
    for (const name of Object.keys(step.input))
      check(name in known, `${file}: ${step.action} has no input ${name}`);
    for (const [name, { required }] of Object.entries(known))
      if (required) check(name in step.input, `${file}: ${step.action} needs input ${name}`);
  }
  walkStrings([entity.spec.steps, entity.spec.output], text => {
    for (const [, name] of text.matchAll(/parameters\.(\w+)/g))
      check(name in fields, `${file}: parameters.${name} is not a declared parameter`);
    for (const [, id, output] of text.matchAll(/steps\.(\w+)\.output\.(\w+)/g)) {
      check(stepIds.has(id), `${file}: no step ${id}`);
      check(publishOutputs.includes(output), `${file}: publish step has no output ${output}`);
    }
  });

  // Every values.x in the skeleton must be passed by the fetch:template step.
  const fetchStep = entity.spec.steps.find(s => s.action === 'fetch:template');
  const publishStep = entity.spec.steps.find(s => s.action === 'publish:github:pull-request');
  check(Boolean(fetchStep && publishStep), `${file}: needs a fetch:template and a pull request step`);
  if (!fetchStep || !publishStep) continue;
  const skeleton = path.resolve(dir, fetchStep.input.url);
  const passed = new Set(Object.keys(fetchStep.input.values));
  for (const skeletonFile of listFiles(skeleton))
    for (const [, name] of fs.readFileSync(skeletonFile, 'utf8').matchAll(/values\.(\w+)/g))
      check(passed.has(name), `${skeletonFile}: values.${name} is not passed by ${file}`);

  // --- 3. Render the steps and the skeleton for the example inputs ---------
  check(Boolean(examples[key]), `${file}: no example input in tests/examples.json`);
  for (const example of examples[key] ?? []) {
    // The form validates input against the JSON schema. Repeat the parts
    // that protect the rendered files: required fields and patterns.
    for (const page of [entity.spec.parameters].flat())
      for (const name of page.required ?? [])
        check(name in example.parameters, `${key}/${example.id}: missing required ${name}`);
    for (const [name, value] of Object.entries(example.parameters)) {
      check(name in fields, `${key}/${example.id}: ${name} is not a form field`);
      const pattern = fields[name]?.pattern;
      if (pattern)
        check(new RegExp(pattern).test(value), `${key}/${example.id}: ${name}=${value} fails ${pattern}`);
    }

    const context = {
      parameters: example.parameters,
      user: { ref: 'user:default/example-developer' },
      steps: {
        publish: {
          output: {
            remoteUrl: 'https://github.com/jacqinthebox/lab-config/pull/0',
            pullRequestNumber: 0,
          },
        },
      },
    };
    const steps = renderDeep(renderer, entity.spec.steps, context);
    const fetched = steps.find(s => s.action === 'fetch:template').input;
    const published = steps.find(s => s.action === 'publish:github:pull-request').input;
    renderDeep(renderer, entity.spec.output, context);

    const out = path.join(exampleRoot, key, example.id);
    const valuesContext = renderer.prepareContext({ values: fetched.values });
    for (const skeletonFile of listFiles(skeleton)) {
      const target = path.join(out, fetched.targetPath, path.relative(skeleton, skeletonFile));
      fs.mkdirSync(path.dirname(target), { recursive: true });
      const text = renderer.render(fs.readFileSync(skeletonFile, 'utf8'), valuesContext);
      check(!/\$\{\{|\{%|%\}|\{#/.test(text), `${target}: template syntax left after render`);
      fs.writeFileSync(target, text);
    }
    fs.writeFileSync(
      path.join(out, 'pull-request.md'),
      `# ${published.title}\n\nBranch: \`${published.branchName}\`\n\n${published.description}`,
    );
    rendered.push({ key, example, out, targetPath: fetched.targetPath });
  }
}

// --- 4. Scenario A renders: kustomize builds them inside the real overlay --
// Works on a copy of gitops/, so the working tree is not touched.
function kustomize(dir) {
  const output = execFileSync('kubectl', ['kustomize', dir], { encoding: 'utf8' });
  return YAML.parseAllDocuments(output).map(d => d.toJS());
}
const xrRenders = rendered.filter(r => r.targetPath.startsWith(APPS));

// The XRDs in gitops/ are the real interface. Validate each rendered XR
// against the schema of its XRD, and compare the form with that schema so
// the two cannot drift apart unnoticed.
const xrds = {};
const blocks = path.join(repo, 'gitops/base/building-blocks');
for (const file of fs.existsSync(blocks) ? listFiles(blocks) : []) {
  if (!file.endsWith('.yaml')) continue;
  for (const doc of YAML.parseAllDocuments(fs.readFileSync(file, 'utf8'))) {
    const xrd = doc.toJS();
    if (xrd?.kind === 'CompositeResourceDefinition') xrds[xrd.spec.names.kind] = xrd;
  }
}
function checkAgainstXrd(xr, r) {
  const xrd = xrds[xr.kind];
  if (!xrd) {
    notes.push(`no XRD for ${xr.kind} in gitops/: ${r.example.id} not checked against one`);
    return;
  }
  const [group, version] = xr.apiVersion.split('/');
  const served = xrd.spec.versions.find(v => v.name === version && v.served);
  check(xrd.spec.group === group, `${xr.kind}: XRD group is ${xrd.spec.group}`);
  check(xrd.spec.scope === 'Namespaced', `${xr.kind}: XRD scope is ${xrd.spec.scope}`);
  check(Boolean(served), `${xr.kind}: XRD does not serve ${version}`);
  if (!served) return;
  const schema = served.schema.openAPIV3Schema;
  const validateXr = new Ajv({ strict: false, allErrors: true }).compile(schema);
  check(validateXr(xr), `${r.example.id}: XRD rejects the render: ${JSON.stringify(validateXr.errors)}`);
  // Control: the XRD schema must reject an unknown size, or this proves nothing.
  const specSchema = schema.properties?.spec ?? {};
  if (specSchema.properties?.size)
    check(!validateXr({ ...xr, spec: { ...xr.spec, size: 'XL' } }), `${xr.kind}: XRD accepts size XL`);

  // Every spec field of the XRD that is required must be required in the
  // form; enums and defaults must match; form bounds must be inside the
  // XRD bounds.
  const template = entities.find(e => e.file.includes(`/${r.key}/`)).entity;
  const fields = {};
  walkProperties(template.spec.parameters, (n, f) => {
    fields[n] = f;
  });
  const required = [template.spec.parameters].flat().flatMap(page => page.required ?? []);
  for (const name of specSchema.required ?? [])
    check(required.includes(name), `${r.key}: XRD requires ${name}, the form does not`);
  for (const [name, prop] of Object.entries(specSchema.properties ?? {})) {
    const field = fields[name];
    check(Boolean(field), `${r.key}: XRD field ${name} is not in the form`);
    if (!field) continue;
    check(field.type === prop.type, `${r.key}: ${name} type differs from the XRD`);
    if (prop.enum)
      check(JSON.stringify(field.enum) === JSON.stringify(prop.enum), `${r.key}: ${name} enum differs from the XRD`);
    if (prop.default !== undefined)
      check(field.default === prop.default, `${r.key}: ${name} default differs from the XRD`);
    if (prop.minimum !== undefined)
      check(field.minimum >= prop.minimum, `${r.key}: ${name} minimum is below the XRD`);
    if (prop.maximum !== undefined)
      check(field.maximum <= prop.maximum, `${r.key}: ${name} maximum is above the XRD`);
    if (prop.maxLength !== undefined)
      check(field.maxLength <= prop.maxLength, `${r.key}: ${name} maxLength is above the XRD`);
  }
  for (const name of Object.keys(fields))
    check(name === 'name' || name in (specSchema.properties ?? {}), `${r.key}: form field ${name} is not in the XRD`);
}
for (const mode of ['listed', 'generated']) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), `backstage-poc-${mode}-`));
  fs.cpSync(path.join(repo, 'gitops'), path.join(tmp, 'gitops'), { recursive: true });
  for (const r of xrRenders)
    fs.cpSync(path.join(r.out, 'gitops'), path.join(tmp, 'gitops'), { recursive: true });
  const apps = path.join(tmp, APPS);
  const parentFile = path.join(apps, 'kustomization.yaml');
  const parent = YAML.parse(fs.readFileSync(parentFile, 'utf8'));
  if (mode === 'listed') {
    // Today's wiring: someone adds the folder to the parent kustomization.
    // Entries of the overlay that do not exist on disk are dropped and
    // reported, so a half-finished change elsewhere does not hide our result.
    const missing = parent.resources.filter(r => !fs.existsSync(path.join(apps, r)));
    parent.resources = parent.resources.filter(r => !missing.includes(r));
    if (missing.length) notes.push(`overlay lists missing folders: ${missing.join(', ')}`);
    parent.resources.push(...xrRenders.map(r => path.basename(r.targetPath)));
  } else {
    // Emulates the Flux generator (fluxcd/pkg kustomize, scanManifests): with
    // no kustomization.yaml in the path, every sub-directory that has one
    // becomes a resource. An emulation, not the controller itself.
    parent.resources = fs
      .readdirSync(apps, { withFileTypes: true })
      .filter(e => e.isDirectory() && fs.existsSync(path.join(apps, e.name, 'kustomization.yaml')))
      .map(e => e.name);
    delete parent.labels;
  }
  fs.writeFileSync(parentFile, YAML.stringify(parent));
  let objects = [];
  try {
    objects = kustomize(apps);
  } catch (error) {
    check(false, `kubectl kustomize (${mode}) failed: ${error.stderr ?? error}`);
  }
  for (const r of xrRenders) {
    const name = r.example.parameters.name;
    const xr = objects.find(
      o => o.apiVersion === 'demo.platform/v1alpha1' && o.metadata.name === name,
    );
    const ns = objects.find(o => o.kind === 'Namespace' && o.metadata.name === name);
    check(Boolean(ns), `${mode}: no Namespace ${name} in the build`);
    check(Boolean(xr), `${mode}: no XR ${name} in the build`);
    if (!xr) continue;
    check(xr.metadata.namespace === name, `${mode}: XR ${name} has namespace ${xr.metadata.namespace}`);
    // kustomize sorts keys, so compare with sorted keys on both sides.
    const sorted = o => JSON.stringify(Object.entries(o).sort());
    const got = sorted(xr.spec);
    const want = sorted(r.example.expectSpec);
    check(got === want, `${mode}: XR ${name} spec is ${got}, expected ${want}`);
    if (mode === 'listed') checkAgainstXrd(xr, r);
  }
  fs.rmSync(tmp, { recursive: true, force: true });
}

// --- 5. Radius renders: text checks that need no compiler ------------------
const bicepRenders = rendered.filter(r => r.targetPath.startsWith('radius/'));
for (const r of bicepRenders) {
  const id = r.example.id;
  for (const file of listFiles(path.join(r.out, r.targetPath))) {
    const text = fs.readFileSync(file, 'utf8');
    const count = ch => text.split(ch).length - 1;
    check(count('{') === count('}'), `${id}: unbalanced braces in ${path.basename(file)}`);
    for (const [, symbol] of text.matchAll(/(\w+)\.(?:id|properties)\b/g))
      check(new RegExp(`^resource ${symbol} '`, 'm').test(text), `${id}: ${symbol} is not a resource`);
    check(!/(password|value): '/.test(text), `${id}: a secret is a literal`);
    if (r.key !== 'radius-application') continue;
    const p = r.example.parameters;
    const has = type => text.includes(`'${type}@2025-08-01-preview'`);
    check(has('Radius.Core/applications'), `${id}: no application resource`);
    check(has('Radius.Compute/containers'), `${id}: no container resource`);
    check(has('Radius.Data/postgreSqlDatabases') === p.postgresql, `${id}: postgresql mismatch`);
    check(has('Radius.Storage/objectStorage') === p.objectStorage, `${id}: object storage mismatch`);
    check(has('Radius.Security/secrets') === p.secretStore, `${id}: secret store mismatch`);
  }
}

// --- 6. Radius renders: compile with the bicepconfig.json files of radius/ --
// The rendered files carry no bicepconfig.json. They rely on
// radius/bicepconfig.json and radius/types/bicepconfig.json, which point at
// the Radius edge extension. The renders are compiled at their real path
// below verbatim copies of those two files.
// BICEP: path to a Bicep CLI binary, v0.45.6 or later (older versions cannot
// restore the extension from GHCR).
// DEMO_PLATFORM_EXTENSION: path to demo-platform.tgz, built with
// `rad bicep publish-extension` from radius/types/demo-platform.yaml. Without
// it, files that use the custom type are skipped.
const EDGE_PACKAGE = 'ghcr.io/radius-project/bicep-types-radius';
// The tag `edge` floats. Look up what it points at now, so the report can
// say whether the reference in radius/ is still the current edge build.
let edgeDigest;
try {
  const name = EDGE_PACKAGE.replace('ghcr.io/', '');
  const auth = await (await fetch(`https://ghcr.io/token?scope=repository:${name}:pull`)).json();
  const head = await fetch(`https://ghcr.io/v2/${name}/manifests/edge`, {
    method: 'HEAD',
    headers: {
      Authorization: `Bearer ${auth.token}`,
      Accept: 'application/vnd.oci.image.manifest.v1+json',
    },
  });
  edgeDigest = head.headers.get('docker-content-digest') ?? undefined;
} catch {
  // Informational only; the compile result stands without it.
}
const radiusConfigs = ['radius/bicepconfig.json', 'radius/types/bicepconfig.json'];
let declaredExtension = 'nothing';
for (const config of radiusConfigs) {
  const file = path.join(repo, config);
  check(fs.existsSync(file), `${config} is missing; the rendered Bicep files need it`);
  if (!fs.existsSync(file)) continue;
  // The file may hold comments, so read the reference with a pattern.
  const declared = fs.readFileSync(file, 'utf8').match(/"radius"\s*:\s*"([^"]+)"/)?.[1] ?? 'nothing';
  if (config === radiusConfigs[0]) declaredExtension = declared;
  const isEdgeTag = declared === `br:${EDGE_PACKAGE}:edge`;
  const pinned = declared.startsWith(`br:${EDGE_PACKAGE}@sha256:`) ? declared.split('@')[1] : undefined;
  if (!isEdgeTag && !pinned) notes.push(`${config} declares ${declared}, not the Radius edge extension`);
  if (pinned && edgeDigest && pinned !== edgeDigest)
    notes.push(`${config} pins ${pinned}; the tag edge now points at ${edgeDigest}`);
  if (isEdgeTag) notes.push(`${config} uses the floating tag edge (now ${edgeDigest ?? 'unknown'})`);
}
let bicepNote = 'bicep compile SKIPPED (set BICEP to a Bicep CLI binary)';
const compiledTemplates = [];
if (process.env.BICEP) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'backstage-poc-bicep-'));
  for (const config of radiusConfigs) {
    if (!fs.existsSync(path.join(repo, config))) continue;
    fs.mkdirSync(path.dirname(path.join(tmp, config)), { recursive: true });
    fs.copyFileSync(path.join(repo, config), path.join(tmp, config));
  }
  const extension = process.env.DEMO_PLATFORM_EXTENSION;
  if (extension) fs.copyFileSync(extension, path.join(tmp, 'radius/types/demo-platform.tgz'));
  // The CLI prints a banner for the experimental OCI feature; it is not a
  // diagnostic of the file.
  const diagnostics = text =>
    text.split('\n').filter(l => l.trim() && !l.includes('experimental Bicep features'));
  let compiled = 0;
  let skipped = 0;
  for (const r of bicepRenders) {
    fs.cpSync(path.join(r.out, 'radius'), path.join(tmp, 'radius'), { recursive: true });
    for (const rel of listFiles(path.join(r.out, r.targetPath))) {
      const file = path.join(tmp, path.relative(r.out, rel));
      if (!extension && fs.readFileSync(file, 'utf8').includes('extension demoPlatform')) {
        skipped += 1;
        continue;
      }
      // Warnings keep exit code 0. Build to a file so stderr holds only
      // diagnostics, and treat every diagnostic as a failure.
      const outfile = `${file}.json`;
      const build = spawnBicep(['build', file, '--outfile', outfile]);
      check(build.status === 0, `${r.example.id}: bicep build failed: ${build.stderr}`);
      check(diagnostics(build.stderr).length === 0, `${r.example.id}: bicep build: ${build.stderr}`);
      const lint = spawnBicep(['lint', file]);
      check(
        lint.status === 0 && diagnostics(lint.stdout + lint.stderr).length === 0,
        `${r.example.id}: bicep lint: ${lint.stdout}${lint.stderr}`,
      );
      if (build.status !== 0) continue;
      compiled += 1;
      compiledTemplates.push({
        id: `${r.key}/${r.example.id}`,
        arm: JSON.parse(fs.readFileSync(outfile, 'utf8')),
      });
    }
  }
  fs.rmSync(tmp, { recursive: true, force: true });
  bicepNote = `bicep compiled ${compiled} Radius renders with ${declaredExtension}, skipped ${skipped}`;
}
function spawnBicep(args) {
  const result = spawnSync(process.env.BICEP, args, { encoding: 'utf8', maxBuffer: 64 * 1024 * 1024 });
  return { status: result.status, stdout: result.stdout ?? '', stderr: result.stderr ?? '' };
}

// --- 7. Compiled resources against the Radius type definitions -------------
// RADIUS_TYPES_DIR: a clone of radius-project/resource-types-contrib. Every
// resource in the compiled output is validated against the schema of its
// type, and every property it sets must exist in that schema. The custom
// type comes from radius/types/ in this repository.
let typesNote = 'type definition check SKIPPED (set BICEP and RADIUS_TYPES_DIR)';
if (process.env.RADIUS_TYPES_DIR && compiledTemplates.length) {
  const typesDir = process.env.RADIUS_TYPES_DIR;
  const schemas = {};
  const typeFiles = [
    ...listFiles(typesDir).filter(f => /\/[A-Z]\w+\/\w+\/\w+\.yaml$/.test(f) && !f.includes('/.git/')),
    ...listFiles(path.join(repo, 'radius/types')).filter(f => f.endsWith('.yaml')),
  ];
  for (const file of typeFiles) {
    const doc = YAML.parse(fs.readFileSync(file, 'utf8'));
    if (!doc?.namespace || !doc.types) continue;
    for (const [type, def] of Object.entries(doc.types))
      for (const [version, api] of Object.entries(def.apiVersions ?? {}))
        schemas[`${doc.namespace}/${type}@${version}`] = api.schema;
  }
  // The schemas do not forbid unknown properties, so check names explicitly.
  const unknownKeys = (value, schema, at) => {
    if (!schema || !value || typeof value !== 'object' || Array.isArray(value)) return [];
    return Object.entries(value).flatMap(([key, child]) => {
      const next = schema.properties?.[key] ?? schema.additionalProperties;
      if (!schema.properties?.[key] && typeof schema.additionalProperties !== 'object')
        return schema.properties ? [`${at}.${key}`] : [];
      return unknownKeys(child, next, `${at}.${key}`);
    });
  };
  // Radius type definitions use `type: any`, which JSON schema does not
  // know. Drop it: no type keyword accepts any value.
  const jsonSchema = node => {
    if (Array.isArray(node)) return node.map(jsonSchema);
    if (!node || typeof node !== 'object') return node;
    return Object.fromEntries(
      Object.entries(node)
        .filter(([key, value]) => !(key === 'type' && value === 'any'))
        .map(([key, value]) => [key, jsonSchema(value)]),
    );
  };
  let resources = 0;
  for (const { id, arm } of compiledTemplates) {
    for (const resource of Object.values(arm.resources)) {
      const schema = schemas[resource.type];
      // Radius.Core types are built into Radius; contrib does not define them.
      if (!schema && resource.type.startsWith('Radius.Core/')) continue;
      check(Boolean(schema), `${id}: no type definition for ${resource.type}`);
      if (!schema) continue;
      const properties = resource.properties.properties;
      const validateType = new Ajv({ strict: false, allErrors: true }).compile(jsonSchema(schema));
      check(validateType(properties), `${id}: ${resource.type}: ${JSON.stringify(validateType.errors)}`);
      const unknown = unknownKeys(properties, schema, 'properties');
      check(unknown.length === 0, `${id}: ${resource.type} has unknown ${unknown.join(', ')}`);
      resources += 1;
    }
  }
  let commit = 'unknown commit';
  try {
    commit = execFileSync('git', ['-C', typesDir, 'rev-parse', '--short', 'HEAD'], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    }).trim();
  } catch {
    // Not a git clone; the note says so.
  }
  typesNote = `${resources} compiled resources valid against type definitions (resource-types-contrib ${commit})`;
}

if (failures.length) {
  console.error(failures.map(f => `FAIL ${f}`).join('\n'));
  console.error(`${failures.length} of ${checks} checks failed`);
  process.exit(1);
}
for (const note of notes) console.log(`NOTE ${note}`);
console.log(
  `OK ${checks} checks, ${entities.length} entities, ${rendered.length} example renders (Backstage ${BACKSTAGE_TAG}); ${bicepNote}; ${typesNote}`,
);
