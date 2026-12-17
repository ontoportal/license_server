# Reference license key

Used by `test/lib/encryption_util_test.rb` to check that a license key made before the Ruby/Rails upgrade can still be read.

- `license_key.txt`: made by `EncryptionUtil.encrypt` at tag `pre-upgrade` (Ruby 2.7.8, OpenSSL 1.1.1n) from `raw_data.txt`.
- `public.pem`: public half of a throwaway key pair made for this test only. The private half was not kept.
- `raw_data.txt`: fake appliance ID, organization and date. No real license data.

These files are not the server's keys. Do not regenerate them with newer code: their point is to come from the old one.
