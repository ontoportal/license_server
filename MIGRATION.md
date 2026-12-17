# Moving the license server

This repository was copied from [ncbo/license_server](https://github.com/ncbo/license_server) on 17 December 2026 with its full Git history (114 commits). The code is the easy part. This page lists what else must move so that the new server keeps the history of licenses and so that the Virtual Appliances already installed keep working.

## What the server does

Administrators of Virtual Appliances request a license with their BioPortal account. An administrator approves it, and the server creates a license key: the appliance ID, organisation and end date, encrypted with the server's **private key**. The appliance checks the key with the **public key** shipped in the web interface (`config/keys/public.pem` in `ontoportal_web_ui` and `bioportal_web_ui`, identical to the one in this repository). A daily job emails users whose license is about to expire.

## What must move

| Item | Where it is today | Why it matters |
|---|---|---|
| MySQL database: tables `licenses` and `license_purposes` | NCBO server | The whole history: every request, approval and license key since 2020 |
| Private key `config/keys/private.pem` | NCBO server, not in Git | **Must be kept as is.** A new key would make every new license unreadable by the appliances already installed, until each one updates its web interface |
| `config/license_server_config.rb` | NCBO private config repository | BioPortal URLs, API key, key paths, license validity, emails, SMTP |
| `config/database.yml`, `config/secrets.yml` | NCBO private config repository | Database access and the Rails `secret_key_base` |
| Capistrano stages `config/deploy/*` and GitHub secrets | NCBO private config repository and `ncbo/license_server` settings | Deployment |
| Domain `license.ontoportal.org` | DNS on Cloudflare | Linked from the appliance web interface and from the documentation |

The deployment workflow (`.github/workflows/deploy.yml`) is disabled in this repository until the new deployment is configured.

## Dependency on BioPortal

Users log in with their **BioPortal** account (`$BP_REST_URL`), administrators are BioPortal administrators, and licenses are stored by BioPortal username (`bp_username`). The emails also need the user's address from the BioPortal API, which requires an administrator API key (`$API_KEY`).

Moving the server elsewhere does not change this: it still needs the BioPortal API and an administrator API key from NCBO. Using accounts from another portal would break the link between existing licenses and their users.

## Steps

1. **Prepare the new server.** Ruby 2.7.8 (`.ruby-version`), Rails 5.1.7, MySQL, a web server (Passenger or Puma), and an SMTP account. Ruby 2.7 and Rails 5.1 are no longer supported: upgrade them after the move, not during it.
2. **Get the private files from NCBO** through a secure channel, never through GitHub or email: `private.pem`, the configuration files above, and the database name and user.
3. **Check the key pair.** The public key derived from the private key must be identical to the one in this repository:

   ```bash
   openssl rsa -in config/keys/private.pem -pubout | diff - config/keys/public.pem && echo "key pair OK"
   ```

4. **Stop new requests on the old server** (maintenance page or read-only), so that nothing is lost between the dump and the switch.
5. **Copy the database:**

   ```bash
   # old server
   mysqldump --single-transaction --default-character-set=utf8 <db_name> > license_server.sql
   # new server
   mysql -e "CREATE DATABASE <db_name> CHARACTER SET utf8"
   mysql <db_name> < license_server.sql
   ```

6. **Install and configure the application** (`bundle install`, configuration files, `config/keys/private.pem` readable only by the application user), then check that it reads the existing licenses:

   ```bash
   RAILS_ENV=production bundle exec rails runner '
     puts License.count
     l = License.approved.where.not(license_key: nil).last
     puts EncryptionUtil.decrypt(File.read($PUBLIC_KEY_FILE), l.license_key)'
   ```

   The last line must print `<appliance ID>;<organisation>;<end date>`.
7. **Test on a temporary address:** log in, approve a test request, and load the new key in a test appliance.
8. **Install the daily job:** `RAILS_ENV=production bundle exec whenever --update-crontab --set environment=production`. Remove it from the old server, or users will get two reminders.
9. **Switch `license.ontoportal.org`** to the new server and renew its TLS certificate.
10. **Keep the old server read-only** for a few weeks, then delete the database and the private key there.

## Personal data

The `licenses` table holds names, organisations, BioPortal usernames and free text about projects. Moving it to another organisation is a transfer of personal data: agree on it with NCBO and record it (GDPR for a host in Europe).

## Virtual Appliance only

The license server was built for the Virtual Appliance: the key is checked against the appliance ID that the appliance's API returns (`/admin/update_info`). How licenses should apply to the container installation (`ontoportal_docker`) is still to be decided, after the move.

## Questions for NCBO

- Who sends the private key, the configuration files and the database dump, and how?
- Will NCBO keep providing a BioPortal API key with administrator rights for logins and emails?
- Who manages the `ontoportal.org` DNS on Cloudflare?
- Is the CSV of the first import (`data/ncbo_virtual_appliance_data.csv`, not in Git) still needed, or is it all in the database?
