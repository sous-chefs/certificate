# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../../libraries/validation'

describe Certificate::Cookbook::Validation do
  let(:key) { OpenSSL::PKey::EC.generate('prime256v1') }
  let(:leaf) do
    cert = OpenSSL::X509::Certificate.new
    cert.version = 2
    cert.serial = 1
    cert.subject = cert.issuer = OpenSSL::X509::Name.parse('/CN=example.test')
    cert.public_key = key
    cert.not_before = Time.now - 60
    cert.not_after = Time.now + 3600
    cert.sign(key, OpenSSL::Digest.new('SHA256'))
    cert
  end
  let(:pem) { leaf.to_pem }
  let(:data) { { 'cert' => pem, 'key' => key.to_pem, 'chain' => pem + pem } }

  def check(options = {})
    described_class.validate!(data, **{ manage_key: true, manage_chain: true, require_chain: false }.merge(options))
  end

  it 'accepts a matching private key and multiple certificates' do
    expect { check }.not_to raise_error
  end

  it 'rejects extra content in the leaf' do
    data['cert'] += key.to_pem
    expect { check }.to raise_error(ArgumentError, /certificate/)
  end

  it 'rejects a public key in the private key field' do
    data['key'] = key.public_to_pem
    expect { check }.to raise_error(ArgumentError, /private key/)
  end

  it 'rejects an unrelated private key' do
    data['key'] = OpenSSL::PKey::EC.generate('prime256v1').to_pem
    expect { check }.to raise_error(ArgumentError, /match/)
  end

  it 'rejects joined PEM boundaries without a newline' do
    data['chain'] = pem.chomp + pem
    expect { check }.to raise_error(ArgumentError, /chain/)
  end

  it 'rejects an invalid second chain entry' do
    data['chain'] = pem + "-----BEGIN CERTIFICATE-----\nAAAA\n-----END CERTIFICATE-----"
    expect { check }.to raise_error(ArgumentError, /chain/)
  end

  it 'allows an absent chain unless explicitly required' do
    data.delete('chain')
    expect { check }.not_to raise_error
    expect { check(require_chain: true) }.to raise_error(ArgumentError, /chain/)
  end

  it 'ignores unmanaged material' do
    data['chain'] = data['key'] = 'unused'
    expect { check(manage_key: false, manage_chain: false) }.not_to raise_error
  end
end
