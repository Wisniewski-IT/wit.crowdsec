# Role Name

A brief description of the role goes here.

run molecule test: molecule test -s default
 
## Requirements

Any pre-requisites that may not be covered by Ansible itself or the role should be mentioned here. For instance, if the role uses the EC2 module, it may be a good idea to mention in this section that the boto package is required.

## Role Variables

### CrowdSec Gotify notifications

This role can configure a CrowdSec HTTP notification to a Gotify server and deploys `/etc/crowdsec/notifications/gotify.yaml` when enabled.

Variables (from `defaults/main.yml`):

- `crowdsec_gotify_enabled` (bool): enable or disable deployment of the Gotify notification configuration. Default: `false`.
- `crowdsec_gotify_url` (string): base URL of the Gotify message endpoint, for example `https://gotify.example.com/message`.
- `crowdsec_gotify_token` (string): Gotify application token used to authenticate the HTTP request.
- `crowdsec_gotify_title` (string): title used for Gotify messages. Default: `CrowdSec alert`.
- `crowdsec_gotify_priority` (int): Gotify message priority. Default: `5`.
 - `crowdsec_gotify_notifications` (list): optional list of additional Gotify HTTP notification definitions. Each item can contain `name`, `url`, `token`, and optional `title`, `priority`, `log_level`, and `filename` keys. When defined, the role renders one notification file per item in `/etc/crowdsec/notifications/`.

Gotify-related CrowdSec profiles (control *when* notifications trigger):

- `crowdsec_gotify_profiles_enabled` (bool): enable management of Gotify-specific CrowdSec profiles by this role. Default: `false`.
- `crowdsec_gotify_profile_critical_scenarios` (list): list of scenario names (e.g. `crowdsecurity/ssh-bf`) that should send alerts to the critical Gotify notification profile.
- `crowdsec_gotify_profile_warning_scenarios` (list): list of scenario names that should send alerts to the warning Gotify notification profile.
- `crowdsec_gotify_critical_notification_name` (string): name of the Gotify notification to use for critical alerts. Default: `gotify_critical`.
- `crowdsec_gotify_warning_notification_name` (string): name of the Gotify notification to use for warning alerts. Default: `gotify_warning`.
- `crowdsec_gotify_safe_ip_monitor` (list): list of IP addresses to monitor. Any remediation alert whose source scope is `ip` and whose value is in this list will trigger the critical Gotify notification profile.

When `crowdsec_gotify_enabled` is `true` and the host is Debian, the role renders `templates/gotify-notification.yaml.j2` to `/etc/crowdsec/notifications/gotify.yaml` and reloads the `crowdsec` service so that alerts matching your CrowdSec profiles are sent to Gotify.

A description of the settable variables for this role should go here, including any variables that are in defaults/main.yml, vars/main.yml, and any variables that can/should be set via parameters to the role. Any variables that are read from other roles and/or the global scope (ie. hostvars, group vars, etc.) should be mentioned here as well.

## Dependencies

A list of other roles hosted on Galaxy should go here, plus any details in regards to parameters that may need to be set for other roles, or variables that are used from other roles.

## Example Playbook

Including an example of how to use your role (for instance, with variables passed in as parameters) is always nice for users too:

    - hosts: servers
      roles:
         - { role: username.rolename, x: 42 }

## License

BSD

## Author Information

An optional section for the role authors to include contact information, or a website (HTML is not allowed).

# Ansible Role: common

An Ansible role that manages aedar basic configuration settings on Ubuntu based systems.
https://docs.ansible.com/ansible/latest/user_guide/playbooks_reuse_roles.html
git://bitbucket.org/witconsult/aedar-semaphore.git

t2todL:

- name: Set hostname
  ansible.builtin.hostname:
  name: "{{ common_hostname }}"
  when: common_hostname is not none

  - name: "Ping hosts"
    action: ping

## Supported OS

- Ubuntu

## Role Variables

## Dependencies

## Preparations

### ansible configuration

/etc/ansible/ansible.cfg
depreciation_warnings: False
remote_tmp = ~/.ansible/tmp
local_tmp = ~/.ansible/tmp

### copy ssh key (from main)

### copy ssh id

potentially create root password and allow ssh login as root:

`sudo passwd root sudo sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config sudo systemctl restart ssh`

`ssh-copy-id -i ./.ssh/id_rsa.pub user@server`

### install python & ansible

````sudo add-apt-repository ppa:deadsnakes/ppa
sudo apt-get install -y python3.8 python3-pip virtualenv

sudo apt-add-repository ppa:ansible/ansible
sudo apt-get update
sudo apt-get install ansible -y```
````
