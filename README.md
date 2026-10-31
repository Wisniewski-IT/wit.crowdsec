# wit.crowdsec

An Ansible role for installing and configuring CrowdSec on Debian-family
systems. It can install CrowdSec and selected bouncers, manage scenarios,
collections, country decisions, IP and expression whitelists, CrowdSec console
enrollment, and optional Gotify notifications and profiles.

The role is implemented for CrowdSec on Debian-family systems. It does not
provide a provider abstraction for other security engines or operating systems.

## Requirements

- Ansible with the modules used by the role, including `apt`, `apt_key`,
  `apt_repository`, `command`, `fail`, `file`, `get_url`, `include_role`,W
  `service`, `set_fact`, `template`, and `wait_for`.W
- A Debian-family target with `ansible_facts['os_family'] == 'Debian'` for the
  installation and configuration tasks.
- Privilege escalation for package, service, configuration-file, and cron-free
  system changes. The Molecule scenario runs with `become: true`.
- Access to the CrowdSec PackageCloud repository and GitHub release URL.
- The `wit.dnstools` role in the parent repository when the normal role entry
  point runs outside Molecule.

The role declares no dependencies in `meta/main.yml`, but the default task
entry point includes `wit.dnstools` and imports its `checkhostip` task unless
`molecule_yml` is defined. The DNS check expects `hostip` and uses the
repository's `wit.dnstools` implementation.

## Example

```yaml
- name: Install CrowdSec
  hosts: security_hosts
  become: true
  roles:
    - wit.crowdsec
```

The role defaults to installing CrowdSec when `crowdsec_enabled` is true.
Typical inventory configuration can enable the desired scenarios and whitelist
addresses:

```yaml
crowdsec_enabled: true
crowdsec_package: "crowdsec=1.7.8"

crowdsec_whitelist_ips:
  - 192.0.2.10
  - 2001:db8::10

crowdsec_scenarios_enabled:
  - crowdsecurity/ssh-bf
  - crowdsecurity/http-scan

crowdsec_scenarios_disabled:
  - crowdsecurity/http-probing

crowdsec_collections_disabled:
  - crowdsecurity/base-http-scenarios

crowdsec_country_blocklist:
  - RU
  - NL
```

Do not place real console or Gotify tokens in defaults, examples, or ordinary
inventory files. Store sensitive values in Ansible Vault-backed variables.

## What the role does

When enabled on Debian-family systems, the role:

1. Installs `apt-utils`.
2. Adds the CrowdSec PackageCloud APT key and repository.
3. Installs `systemd`, `curl`, `ca-certificates`, and `gnupg`.
4. Installs the configured CrowdSec package.
5. Installs the configured firewall bouncer package when requested.
6. Starts CrowdSec and waits for its Local API before `cscli` operations.
7. Manages whitelist configuration, scenarios, collections, and country
   decisions when corresponding variables are configured.
8. Optionally configures console enrollment, Gotify notifications, Gotify
   profiles, and additional bouncers.
9. Restarts or reloads CrowdSec when the relevant configuration changes.

When `crowdsec_enabled` is false on Debian, it attempts to stop and disable the
`crowdsec`, `crowdsec-firewall-bouncer`, and `cs-firewall-bouncer` services, then
ends processing for the host. Service stop/disable failures are ignored.

## Variables

Defaults are defined in `defaults/main.yml`. Variables are normally overridden
from `host_vars` or `group_vars` in the parent repository.

### Installation and service variables

| Variable | Default | Description |
| --- | --- | --- |
| `crowdsec_enabled` | `true` | Enables installation and configuration. On Debian, false stops/disables known services and ends the host. |
| `crowdsec_package` | `crowdsec` | APT package specification. A version may be pinned, for example `crowdsec=1.7.8`. |
| `crowdsec_lapi_host` | `127.0.0.1` | Host used by `wait_for` when checking the CrowdSec Local API. |
| `crowdsec_lapi_port` | `8080` | Port used by `wait_for` when checking the Local API. |
| `crowdsec_console_token` | Not defined | When defined, runs `cscli console enroll <token>` and applies the `console` tag. |

The following defaults exist but are not referenced by the current task files:

| Variable | Default |
| --- | --- |
| `crowdsec_download_baseurl` | `https://github.com/crowdsecurity/crowdsec/releases/download/` |
| `crowdsec_tarball` | `crowdsec-release.tgz` |
| `crowdsec_install_target_dir` | `/var/tmp` |
| `crowdsec_config_file_base` | `/etc/crowdsec` |
| `crowdsec_install_dir_agent` | `/usr/local/bin/` |
| `crowdsec_install_dir_bouncer` | `/usr/local/bin` |

Do not assume these unused defaults control the current APT installation path.

### Scenarios, collections, and decisions

| Variable | Default | Description |
| --- | --- | --- |
| `crowdsec_scenarios_enabled` | `[]` | Scenarios passed to `cscli scenarios install`. |
| `crowdsec_scenarios` | Not defined | Legacy fallback used only when `crowdsec_scenarios_enabled` is undefined. |
| `crowdsec_scenarios_disabled` | `[]` | Scenarios passed to `cscli scenarios disable`. |
| `crowdsec_collections_disabled` | `[]` | Collections passed to `cscli collections disable`. |
| `crowdsec_country_blocklist` | `[]` | Country values added as `Country` decisions. |
| `crowdsec_country_blocklist_duration` | `1095d` | Duration passed to `cscli decisions add`. |

Country configuration first runs `cscli hub update`, installs the
`crowdsecurity/geoip-enrich` parser with errors ignored, and then adds one
country decision per list item. The decision tasks are marked
`changed_when: false`; the role does not remove country decisions when a country
is removed from the variable.

Scenario and collection commands also ignore command failures and are marked
`changed_when: false`. Scenario and collection changes notify the `Reload
crowdsec` handler.

### Bouncers

The default bouncer map is:

```yaml
crowdsec_bouncers:
  cs-firewall-bouncer:
    version: latest
```

The map is treated as a dictionary keyed by package/repository name. Each item
may contain a `version` value, but the current tasks do not use that value when
installing packages.

| Variable | Default | Description |
| --- | --- | --- |
| `crowdsec_bouncers` | `{cs-firewall-bouncer: {version: latest}}` | Bouncer map iterated by the repository and installation tasks. |
| `crowdsec_bouncers_official` | See `defaults/main.yml` | Declared metadata for official bouncers, but not consumed by the current task file. |

When the `cs-firewall-bouncer` key exists on Debian, the role installs the
`crowdsec-firewall-bouncer-iptables` package. Other keys are used to add a
PackageCloud repository and install a package with the same key as its package
name. Bouncer installation errors are ignored.

The `crowdsec_bouncers_official` map contains metadata for
`crowdsec-firewall-bouncer`, `crowdsec-nginx-bouncer`, and
`crowdsec-custom-bouncer`, but changing that map alone does not change the
current installation behavior.

### Whitelists

| Variable | Default | Description |
| --- | --- | --- |
| `crowdsec_whitelist_ips` | `[]` | Additional IPv4/IPv6 addresses rendered into the whitelist. |
| `crowdsec_whitelist_expressions` | `[]` | Additional CrowdSec expressions rendered into the whitelist. |

When enabled on Debian, the role writes
`/etc/crowdsec/parsers/s02-enrich/whitelists.yaml` as root/root mode `0644` and
notifies `Reload crowdsec`.

The generated whitelist always includes `::1`, `127.0.0.0/8`,
`192.168.0.0/16`, `10.0.0.0/8`, and `172.16.0.0/12`. Configured IPs are added
to the `ip` list. Configured expressions are added to the `expression` list
when the value is a non-string sequence with at least one item.

### Gotify notifications

| Variable | Default | Description |
| --- | --- | --- |
| `crowdsec_gotify_enabled` | `false` | Enables the single default Gotify notification file on Debian. |
| `crowdsec_gotify_url` | `""` | Base Gotify message URL. The template appends `?token=`. |
| `crowdsec_gotify_token` | `""` | Token appended to the Gotify URL. Store it in Vault. |
| `crowdsec_gotify_title` | `CrowdSec alert` | Default Gotify message title. |
| `crowdsec_gotify_priority` | `5` | Default Gotify message priority. |
| `crowdsec_gotify_notifications` | `[]` | Additional notification definitions rendered one file per item. |

When enabled, the default notification is written to
`/etc/crowdsec/notifications/gotify.yaml` as root/root mode `0644`.
Additional items are written to
`/etc/crowdsec/notifications/<filename-or-name>.yaml` with root/root mode
`0644`.

Each additional notification item supports:

| Field | Default | Description |
| --- | --- | --- |
| `name` | Required by template | Notification name. |
| `url` | Required by template | Base Gotify message URL. |
| `token` | Required by template | Token appended to the URL. |
| `title` | `crowdsec_gotify_title` | Message title. |
| `priority` | `crowdsec_gotify_priority` | Message priority. |
| `log_level` | `info` | CrowdSec notification log level. |
| `filename` | `name` | Output filename without the `.yaml` suffix. |

Example:

```yaml
crowdsec_gotify_notifications:
  - name: gotify_critical
    url: "{{ vault_gotify_url }}"
    token: "{{ vault_crowdsec_gotify_token }}"
    title: "CrowdSec critical"
    priority: 8
    filename: gotify-critical
```

### Gotify profiles

| Variable | Default | Description |
| --- | --- | --- |
| `crowdsec_gotify_profiles_enabled` | `false` | Enables the Gotify profile directory and profile template path on Debian. |
| `crowdsec_gotify_profile_critical_scenarios` | `[]` | Scenario names sent to the critical notification. |
| `crowdsec_gotify_profile_warning_scenarios` | `[]` | Scenario names sent to the warning notification. |
| `crowdsec_gotify_critical_notification_name` | `gotify_critical` | Notification name referenced by the critical profile. |
| `crowdsec_gotify_warning_notification_name` | `gotify_warning` | Notification name referenced by the warning profile. |
| `crowdsec_gotify_safe_ip_monitor` | `[]` | IP values that trigger the critical profile for remediation alerts. |

When profiles are enabled on Debian, the role creates
`/etc/crowdsec/profiles` as root/root mode `0755`. It writes
`/etc/crowdsec/profiles/gotify.yaml` as root/root mode `0644` only when at
least one critical scenario, warning scenario, or safe IP is configured.
The generated profiles filter remediation alerts and reference the configured
notification names.

## Task tags

- `console`: applies to the CrowdSec console enrollment task.
- `domain-export`: not defined by this role.

No tag is defined for the main installation, bouncer, whitelist, scenario,
collection, country, or Gotify tasks. The `console` tag does not itself add a
condition; the enrollment task still requires `crowdsec_console_token` to be
defined.

## Execution and delegation

The normal role tasks run on the target host. They are not delegated to
localhost. The initial DNS check is a special exception: unless `molecule_yml`
is defined, the role includes `wit.dnstools`'s `checkhostip` task file.

The role uses privilege escalation indirectly through the play. The Molecule
converge play sets `become: true`; callers should do the same for package,
service, and `/etc/crowdsec` changes.

The main task file uses gathered facts including:

- `ansible_facts['os_family']`
- `ansible_facts['distribution']`
- `ansible_facts['distribution_release']`
- `molecule_yml` to select the test installation path and skip the DNS check.

## Idempotency and side effects

APT, repository, key, service, file, and template tasks use normal Ansible
state management. The `cscli` commands for scenarios, collections, country
decisions, and parser installation are less strictly idempotent:

- Scenario and collection commands ignore failures and report no change.
- Country decision commands report no change and do not remove old decisions.
- GeoIP parser installation ignores failures.
- Bouncer installation ignores failures.
- The console enrollment command is run whenever its variable is defined; the
  task has no explicit `changed_when` or idempotency guard.

Changing whitelist, Gotify, or profile templates notifies the `Reload crowdsec`
handler. The final task always restarts the `crowdsec` service on Debian, even
when no earlier task changed a file.

The role may create or modify:

- APT key and repositories.
- CrowdSec and bouncer packages.
- CrowdSec services and their enabled state.
- `/etc/crowdsec/parsers/s02-enrich/whitelists.yaml`.
- `/etc/crowdsec/notifications/gotify.yaml`.
- Additional files under `/etc/crowdsec/notifications/`.
- `/etc/crowdsec/profiles/gotify.yaml` and its parent directory.
- CrowdSec scenarios, collections, parser state, and decisions through `cscli`.

## Molecule testing

The repository contains a default Molecule scenario using a privileged Ubuntu
24.04 test container. The scenario:

- Installs `apt-utils` and runs `preinstall.sh` to provide a fake `systemctl`.
- Sets `crowdsec_bouncers` to firewall and nginx bouncers with pinned version
  values, although the current tasks do not consume those versions.
- Uses a separate package download and `dpkg` path when `molecule_yml` exists.
- Verifies that the CrowdSec package and `/etc/crowdsec` directory exist.
- Configures `yamllint` and `ansible-lint` as Molecule lint commands.

Do not run Molecule or any Ansible playbook during documentation review unless
explicitly requested.

## Limitations and known discrepancies

- The role is guarded primarily for Debian-family systems; non-Debian support
  is not implemented by the installation/configuration tasks.
- `meta/main.yml` declares no dependencies even though `tasks/main.yml`
  includes `wit.dnstools` outside Molecule.
- `crowdsec_download_baseurl`, `crowdsec_tarball`, installation directories,
  and `crowdsec_bouncers_official` are declared defaults but are unused by the
  current tasks.
- Bouncer `version` values are accepted in configuration examples but ignored
  by the current APT installation tasks.
- The default `cs-firewall-bouncer` package condition uses the key
  `cs-firewall-bouncer`, while the installed package name is
  `crowdsec-firewall-bouncer-iptables`.
- The test package URL is hard-coded to an Ubuntu Noble amd64 CrowdSec 1.6.8
  package and is only used when `molecule_yml` is defined.
- The role permits `allow_unauthenticated: true` for CrowdSec and bouncer APT
  package installation.
- The role's task names and conditions say Debian, but the actual guard uses
  Ansible's broader `os_family == 'Debian'` value.
- The README previously contained unrelated template text and did not describe
  the implementation comprehensively.

## Safe validation

These checks do not execute an Ansible playbook:

```text
yamllint .
ansible-lint .
```

For documentation-only changes, also parse fenced YAML examples and use a
Markdown linter if one is installed in the repository environment. Review
existing lint failures separately from documentation changes.
