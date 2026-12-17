require 'test_helper'

# License keys are read by OntoPortal Virtual Appliances that are already
# installed and that we cannot update. These tests pin the key format so that
# the Ruby/Rails upgrade cannot change it without a failing test.
#
# Format: "<RSA(aes_key)>|<AES-256-CBC(raw_data)>", both parts Base64 encoded.
# The AES key is encrypted with the RSA *private* key (PKCS#1 v1.5 padding),
# the appliance decrypts it with the public key config/keys/public.pem.
# raw_data is "<appliance_id>;<organization>;<valid_date>" (licenses_controller.rb).
class EncryptionUtilTest < ActiveSupport::TestCase
  FIXTURES = Rails.root.join('test', 'fixtures', 'files', 'license_format')
  RAW_DATA = '11111111-2222-4333-8444-555555555555;Example Organization;2028-01-31'

  # Same logic as LicenseKeyDecrypter in ontoportal/ontoportal_web_ui and
  # ncbo/bioportal_web_ui (app/services/license_key_decrypter.rb, identical in
  # both, ontoportal_web_ui commit 773ae4351d). Keep it a copy, not a call to
  # EncryptionUtil: it stands for code we do not control.
  def appliance_decrypt(public_pem, license_key)
    encrypted_key, encrypted_data = license_key.split('|').map { |a| Base64.decode64(a) }
    public_key = OpenSSL::PKey::RSA.new(public_pem)
    cipher = OpenSSL::Cipher::AES256.new(:CBC)
    cipher.decrypt
    cipher.key = public_key.public_decrypt(encrypted_key)
    cipher.update(encrypted_data) + cipher.final
  end

  setup do
    @key = OpenSSL::PKey::RSA.new(2048)
    @private_pem = @key.to_pem
    @public_pem = @key.public_key.to_pem
  end

  test 'a new license key is readable by the appliances' do
    license_key = EncryptionUtil.encrypt(@private_pem, RAW_DATA)
    assert_equal RAW_DATA, appliance_decrypt(@public_pem, license_key)
  end

  test 'a new license key round-trips through EncryptionUtil' do
    license_key = EncryptionUtil.encrypt(@private_pem, RAW_DATA)
    assert_equal RAW_DATA, EncryptionUtil.decrypt(@public_pem, license_key)
  end

  test 'a new license key has the expected structure' do
    license_key = EncryptionUtil.encrypt(@private_pem, RAW_DATA)
    parts = license_key.split('|')
    assert_equal 2, parts.size
    encrypted_aes_key, crypt = parts.map { |a| Base64.decode64(a) }
    assert_equal @key.n.num_bytes, encrypted_aes_key.bytesize, 'RSA block size'
    assert_equal 32, @key.public_key.public_decrypt(encrypted_aes_key).bytesize, 'AES-256 key'
    assert_equal 0, crypt.bytesize % 16, 'AES-CBC block size'
    assert_operator license_key.bytesize, :<=, 1024, 'licenses.license_key is limited to 1024'
  end

  test 'a license key generated before the upgrade is still readable' do
    # Generated once with the pre-upgrade code (tag pre-upgrade: Ruby 2.7.8,
    # OpenSSL 1.1.1n) and a throwaway key pair; only the public key is kept.
    public_pem = File.read(FIXTURES.join('public.pem'))
    license_key = File.read(FIXTURES.join('license_key.txt'))
    expected = File.read(FIXTURES.join('raw_data.txt'))

    assert_equal expected, EncryptionUtil.decrypt(public_pem, license_key)
    assert_equal expected, appliance_decrypt(public_pem, license_key)
  end

  test 'a license key signed with another private key is rejected' do
    license_key = EncryptionUtil.encrypt(OpenSSL::PKey::RSA.new(2048).to_pem, RAW_DATA)
    assert_raises(OpenSSL::PKey::RSAError) { appliance_decrypt(@public_pem, license_key) }
  end
end
