# wit.crowdsec: AI implementation guide

This file is operational guidance for AI agents modifying the role. The task
files and templates are the source of truth. Read them before changing or
claiming behavior. Do not infer support from variable names, unused defaults,
or the README.

## Role boundary

`wit.crowdsec` manages CrowdSec on Debian-family systems. Its current default
entry point can:

- Install CrowdSec from the CrowdSec PackageCloud APT repository.
- Stop and disable known CrowdSec services when disabled.
- Install selected bouncer packages.
- Enroll an instance in the CrowdSec console.
- Install and disable scenarios and collections with `cscli`.
- Add country-scoped decisions and install the GeoIP enricher parser.
- Render IP and expression whitelist configuration.
- Render one or more Gotify notification configurations.
- Render optional Gotify profiles.
- Include `wit.dnstools`'s `checkhostip` task outside Molecule.

No other security provider is implemented. Do not add provider claims to the
documentation without adding provider detection and task implementation.

## Source-of-truth map

| Behavior | Source |
| --- | --- |
| Role defaults | `defaults/main.yml` |
| Role-local variables | `vars/main.yml` |
| Main task flow and all configuration actions | `tasks/main.yml` |
| Reload handler | `handlers/main.yml` |
| Whitelist output | `templates/whitelists.yaml.j2` |
| Default Gotify notification | `templates/gotify-notification.yaml.j2` |
| Additional Gotify notification | `templates/gotify-notification-item.yaml.j2` |
| Gotify profiles | `templates/gotify-profiles.yaml.j2` |
| Template inventory comment | `templates/main.yml` |
| Role metadata and declared dependencies | `meta/main.yml` |
| Molecule setup and verification | `molecule/default/` |
| Repository usage and overrides | Parent `aedar.yml`, `host_vars`, and `group_vars` |
| Local modification rules | `.windsurfrules` |

The role currently has no role-local `files/`, plugins, filters, lookups,
handlers beyond `Reload crowdsec`, or additional task files. Re-check the tree
before relying on this inventory.

## Task entry point and flow

`tasks/main.yml` is the default entry point. Its order matters:

1. Outside Molecule, include `wit.dnstools` with `tasks_from: checkhostip`.
2. If Debian and `crowdsec_enabled` is false, stop/disable three service names
   with `failed_when: false`, then call `meta: end_host`.
3. If Debian and enabled, install `apt-utils`, the CrowdSec APT key, the
   CrowdSec repository, and base dependencies.
4. Install the production package outside Molecule, or use the hard-coded
   download/dpkg path when `molecule_yml` is defined.
5. Optionally enroll with `cscli console enroll` when
   `crowdsec_console_token` is defined.
6. Install the firewall bouncer package when the `cs-firewall-bouncer` key is
   present.
7. If a country list exists, update the hub, install the GeoIP parser, and add
   country decisions.
8. Render the whitelist file.
9. Ensure the CrowdSec service and Local API are available before `cscli`
   operations. On failure, collect `systemctl` and journal output and fail.
10. Disable configured collections and scenarios.
11. Install configured scenarios, using `crowdsec_scenarios_enabled` or the
    legacy `crowdsec_scenarios` fallback.
12. Render optional Gotify notification and profile files.
13. Add APT repositories and install non-firewall bouncers.
14. Restart CrowdSec on Debian.

The role has no tag wrapping the general installation/configuration flow. The
console task alone has the `console` tag.

## Inputs and defaults

Only `defaults/main.yml` establishes role defaults. `vars/main.yml` contains
only a comment and no variables. Parent inventory values may override the
following defaults:

| Variable | Default | Implementation notes |
| --- | --- | --- |
| `crowdsec_download_baseurl` | GitHub release URL | Declared but unused by current tasks. |
| `crowdsec_tarball` | `crowdsec-release.tgz` | Declared but unused. |
| `crowdsec_install_target_dir` | `/var/tmp` | Declared but unused. |
| `crowdsec_config_file_base` | `/etc/crowdsec` | Declared but unused. |
| `crowdsec_install_dir_agent` | `/usr/local/bin/` | Declared but unused. |
| `crowdsec_install_dir_bouncer` | `/usr/local/bin` | Declared but unused. |
| `crowdsec_package` | `crowdsec` | Passed directly to Debian `apt`. |
| `crowdsec_enabled` | `true` | Controls most main-path actions and ends Debian hosts early when false. |
| `crowdsec_lapi_host` | `127.0.0.1` | Used by `wait_for`. |
| `crowdsec_lapi_port` | `8080` | Used by `wait_for`. |
| `crowdsec_country_blocklist` | `[]` | Loop input for country decisions. |
| `crowdsec_country_blocklist_duration` | `1095d` | Passed to `cscli decisions add`. |
| `crowdsec_bouncers` | Map with `cs-firewall-bouncer` and `version: latest` | Controls bouncer repository/package loops. |
| `crowdsec_scenarios_enabled` | `[]` | Preferred scenario installation list. |
| `crowdsec_scenarios_disabled` | `[]` | Scenario disable list. |
| `crowdsec_collections_disabled` | `[]` | Collection disable list. |
| `crowdsec_whitelist_ips` | `[]` | Extra whitelist IP values. |
| `crowdsec_whitelist_expressions` | `[]` | Extra whitelist expressions. |
| `crowdsec_gotify_enabled` | `false` | Enables the default Gotify template on Debian. |
| `crowdsec_gotify_url` | `""` | Rendered as `<url>?token=<token>`. |
| `crowdsec_gotify_token` | `""` | Sensitive Gotify token. |
| `crowdsec_gotify_title` | `CrowdSec alert` | Default notification title. |
| `crowdsec_gotify_priority` | `5` | Default notification priority. |
| `crowdsec_gotify_notifications` | `[]` | Additional notification map list. |
| `crowdsec_gotify_profiles_enabled` | `false` | Enables profile directory/profile path on Debian. |
| `crowdsec_gotify_profile_critical_scenarios` | `[]` | Critical profile scenario list. |
| `crowdsec_gotify_profile_warning_scenarios` | `[]` | Warning profile scenario list. |
| `crowdsec_gotify_critical_notification_name` | `gotify_critical` | Critical profile notification reference. |
| `crowdsec_gotify_warning_notification_name` | `gotify_warning` | Warning profile notification reference. |
| `crowdsec_gotify_safe_ip_monitor` | `[]` | IP list for safe-IP remediation alerts. |
| `crowdsec_bouncers_official` | Map in defaults | Declared metadata, not read by current tasks. |

These variables are used but have no role default:

- `crowdsec_console_token`
- `crowdsec_scenarios` (legacy fallback)
- `molecule_yml` (Molecule control variable)
- `hostip` and `wp_copy` through the included `wit.dnstools` task.

Never describe an undefined variable as having a role default.

## Complex input contracts

### Bouncers

`crowdsec_bouncers` is iterated with `dict2items`. Keys become repository and
package names. The current default is equivalent to:

```yaml
crowdsec_bouncers:
  cs-firewall-bouncer:
    version: latest
```

The `version` value is not read by the installation tasks. The special
`cs-firewall-bouncer` key installs `crowdsec-firewall-bouncer-iptables` and is
excluded from the generic repository/package loops. Every other key causes a
PackageCloud repository to be created and an APT package with that key to be
installed. Generic bouncer installation ignores errors.

### Scenario and collection lists

Lists are passed item-by-item to `cscli` commands. The role does not validate
names before calling `cscli`. `crowdsec_scenarios_enabled` takes precedence;
when it is undefined, `crowdsec_scenarios` is used. Install and disable tasks
ignore failures and set `changed_when: false`.

### Whitelist values

`crowdsec_whitelist_ips` is rendered as quoted values under `whitelist.ip`.
The template always emits loopback/private network entries. Expressions are
rendered only when the value is a non-string sequence with length greater than
zero and are quoted under `whitelist.expression`.

### Gotify notification list

Each `crowdsec_gotify_notifications` item is rendered by
`gotify-notification-item.yaml.j2` and must provide `name`, `url`, and `token`.
Optional keys are `title`, `priority`, `log_level`, and `filename`. The output
path is `/etc/crowdsec/notifications/<item.filename or item.name>.yaml`.

The template appends `?token=` unconditionally. It does not URL-encode values or
handle an existing query string. Do not document different URL behavior.

### Gotify profiles

Profiles are written only when `crowdsec_gotify_profiles_enabled` is true and
at least one of the three lists is non-empty:

- `crowdsec_gotify_profile_critical_scenarios`
- `crowdsec_gotify_profile_warning_scenarios`
- `crowdsec_gotify_safe_ip_monitor`

The generated filters use `Alert.Remediation == true`. The safe-IP profile also
requires `Alert.Source.Scope == "ip"` and checks `Alert.Source.Value` against
the configured values.

## Side effects and execution context

The role's normal tasks run on the target host. No normal task in
`tasks/main.yml` sets `delegate_to`. The initial `wit.dnstools` include follows
that role's own delegation rules.

The role requires privilege escalation for APT, services, `/etc/crowdsec`
files, and package installation. The target is modified by:

- Adding the CrowdSec PackageCloud key and repository.
- Adding bouncer PackageCloud repositories.
- Installing or attempting to install packages.
- Starting, stopping, disabling, reloading, and restarting services.
- Running `cscli`, `dpkg`, `systemctl`, and `journalctl` commands.
- Writing templates below `/etc/crowdsec`.
- Creating `/etc/crowdsec/profiles` when profile management is enabled.

The Local API wait uses `crowdsec_lapi_host`, `crowdsec_lapi_port`, and a
60-second timeout. Its rescue block captures service status and the last 200
journal lines before failing.

## Idempotency, errors, and safety

APT, repository, service, directory, and template tasks use Ansible state
modules. Several command tasks deliberately weaken strict idempotency or error
handling:

- `cscli console enroll` has no explicit `changed_when` or error suppression.
- GeoIP parser installation uses `failed_when: false`.
- Collection disable and scenario install/disable commands use
  `failed_when: false` and `changed_when: false`.
- Country decision commands use `changed_when: false` and do not remove
  decisions for countries no longer listed.
- Generic bouncer installation uses `ignore_errors: true`.
- Molecule `dpkg` operations use `ignore_errors: true`.
- The final Debian restart runs regardless of whether a preceding task changed.

When `crowdsec_enabled` is false on Debian, service stop/disable failures are
ignored and `meta: end_host` prevents later tasks for that host. Do not remove
this early exit when documenting the disabled behavior.

The APT package tasks set `allow_unauthenticated: true` for CrowdSec and generic
bouncer packages. Treat this as an existing security-relevant behavior; do not
silently claim authenticated package installation.

The API key/token values are rendered directly into configuration files. Keep
all real credentials in Vault-backed variables and do not enable debug output or
print secret-bearing variables during diagnostics.

## Testing path

The repository has a Molecule `default` scenario:

- Docker driver.
- Privileged `quay.io/ansible/ubuntu2404-test-container:main` image.
- `molecule_yml` set by Molecule, which skips the DNS check and selects the
  hard-coded test package path.
- `converge.yml` sets `crowdsec_bouncers` to firewall and nginx entries.
- `verify.yml` checks for the `crowdsec` package and `/etc/crowdsec`.
- Molecule lint configuration runs `yamllint .` and `ansible-lint .`.

Do not run Molecule or any playbook for documentation review.

## Safe modification workflow

Before changing the role:

1. Read `defaults/main.yml` and the task/template file that owns the behavior.
2. Trace all conditions, loops, registered variables, notifications, and
   `molecule_yml` branches.
3. Inspect parent `host_vars`, `group_vars`, and playbooks for real overrides.
4. Preserve existing comments, especially security notes and TODOs.
5. Do not add a variable to documentation until it is found in defaults, task
   usage, templates, or verified parent inventory.
6. For a new bouncer, trace its key through the special firewall path or the
   generic repository/package loops; do not assume version pinning works.
7. For a new notification field, trace it through the Jinja template and output
   filename logic.
8. For a new provider or operating system, add implementation guards and tests
   before documenting support.
9. Do not alter error suppression, service ordering, or package trust settings
   as part of a documentation-only change.
10. Keep secrets out of defaults, examples, generated documentation, and logs.

## Known discrepancies

- `meta/main.yml` declares no dependency even though the default tasks include
  `wit.dnstools` outside Molecule.
- Several installation-path defaults and `crowdsec_bouncers_official` are
  unused.
- Bouncer version values are configured but not consumed by current tasks.
- The firewall bouncer configuration key is `cs-firewall-bouncer`, while the
  installed package is `crowdsec-firewall-bouncer-iptables`.
- `crowdsec_console_token` is used without a role default.
- `crowdsec_scenarios` is a legacy fallback without a role default.
- The test package URL is fixed to Ubuntu Noble amd64 CrowdSec 1.6.8.
- `allow_unauthenticated: true` is active for package installs.
- The current task file ends with an unconditional Debian CrowdSec restart.

If source behavior changes, update this file and `README.md` from the new
implementation. Never rely on this document instead of reading the code.

## Safe verification

Use checks that do not execute an Ansible playbook:

```text
yamllint .
ansible-lint .
```

For documentation-only changes, parse fenced YAML examples, check Markdown
structure, and review the role repository diff. Report pre-existing lint
failures separately from failures introduced by the current change.
