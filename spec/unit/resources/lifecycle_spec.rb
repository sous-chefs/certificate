require_relative '../../spec_helper'

describe 'certificate_manage lifecycle' do
  step_into :certificate_manage
  platform 'ubuntu'

  context 'with externally managed key and chain' do
    recipe do
      certificate_manage 'public' do
        data_bag_type 'none'
        plaintext_cert 'leaf'
        manage_key false
        manage_chain false
      end
    end

    it { is_expected.to create_file('/etc/ssl/certs/fauxhai.local.pem').with(content: 'leaf') }
    it { is_expected.not_to create_directory('/etc/ssl/private') }
    it { is_expected.not_to create_file('/etc/ssl/private/fauxhai.local.key') }
    it { is_expected.not_to create_file('/etc/ssl/certs/Fauxhai-bundle.crt') }
  end

  context 'when retiring just the leaf' do
    recipe do
      certificate_manage 'public' do
        manage_key false
        manage_chain false
        action :delete
      end
    end

    it { is_expected.to delete_file('/etc/ssl/certs/fauxhai.local.pem').with(sensitive: true) }
    it { is_expected.not_to delete_file('/etc/ssl/private/fauxhai.local.key') }
    it { is_expected.not_to delete_file('/etc/ssl/certs/Fauxhai-bundle.crt') }
  end

  context 'when removing a key from a combined file' do
    recipe do
      certificate_manage 'tls' do
        data_bag_type 'none'
        plaintext_cert 'leaf'
        combined_file true
        manage_key false
        manage_chain false
      end
    end

    it { is_expected.to create_file('/etc/ssl/certs/fauxhai.local.pem').with(content: 'leaf', backup: false) }
  end

  context 'with service key ownership' do
    recipe do
      certificate_manage 'tls' do
        data_bag_type 'none'
        plaintext_cert 'leaf'
        plaintext_key 'key'
        key_owner 'proxy'
        key_group 'tls'
        key_backup 2
      end
    end

    it { is_expected.to create_file('/etc/ssl/private/fauxhai.local.key').with(owner: 'proxy', group: 'tls', backup: 2) }
    it { is_expected.to create_directory('/etc/ssl/private').with(owner: 'root', group: 'root') }
    it { is_expected.to create_file('/etc/ssl/certs/fauxhai.local.pem').with(owner: 'root', group: 'root') }
  end

  context 'with a combined file and no chain' do
    recipe do
      certificate_manage 'tls' do
        data_bag_type 'none'
        plaintext_cert 'leaf'
        plaintext_key 'key'
        plaintext_chain 'unused'
        manage_chain false
        combined_file true
        key_group 'tls'
      end
    end

    it { is_expected.to create_file('/etc/ssl/certs/fauxhai.local.pem').with(content: "leaf\nkey", group: 'tls', backup: false) }
  end
end

describe 'certificate_manage PEM checks' do
  step_into :certificate_manage
  platform 'ubuntu'

  recipe do
    certificate_manage 'invalid' do
      data_bag_type 'none'
      plaintext_cert 'invalid'
      validate_pem true
    end
  end

  it 'rejects invalid material on create' do
    expect { chef_run }.to raise_error(ArgumentError, /Invalid PEM certificate/)
  end
end
