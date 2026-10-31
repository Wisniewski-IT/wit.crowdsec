## Implementation discrepancies recorded
meta/main.yml declares no dependency even though the default task path includes wit.dnstools.
Several installation-path variables and crowdsec_bouncers_official are defined but unused.
Bouncer version values are configured but ignored by installation tasks.
crowdsec_console_token and legacy crowdsec_scenarios have no role defaults.
The Molecule package URL is hard-coded to Ubuntu Noble amd64 CrowdSec 1.6.8.
APT installation uses allow_unauthenticated: true.
Several cscli operations suppress errors or report no changes.
Country decisions are not removed when removed from configuration.
The final Debian CrowdSec restart runs unconditionally.
The role contains source-level lint and metadata issues.

## Validation
ansible-lint . reported 40 pre-existing violations.
yamllint . reported pre-existing formatting and metadata violations.
No Markdown linter is installed.
The role submodule already had source changes in defaults/main.yml, tasks/main.yml, and templates/whitelists.yaml.j2; those files were not modified.