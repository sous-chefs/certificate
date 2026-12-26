# frozen_string_literal: true

require 'openssl'

module Certificate
  module Cookbook
    module Validation
      module_function

      def validate!(data, manage_key:, manage_chain:, require_chain:)
        leaf = certificates(data['cert'], 'certificate')
        raise ArgumentError, 'Expected one leaf certificate' unless leaf.size == 1

        validate_key!(leaf.first, data['key']) if manage_key
        raise ArgumentError, 'Cannot require an unmanaged chain' if require_chain && !manage_chain

        if manage_chain && (require_chain || !data['chain'].to_s.strip.empty?)
          certificates(data['chain'], 'chain')
        end
      end

      def certificates(text, label)
        message = "Invalid PEM #{label}"
        blocks = text.to_s.strip.split(/(?=^-----BEGIN CERTIFICATE-----)/)
        raise ArgumentError, message if blocks.empty?

        blocks.map do |block|
          raise ArgumentError, message unless block.strip.match?(%r{\A-----BEGIN CERTIFICATE-----\r?\n[A-Za-z0-9+/=\r\n]+-----END CERTIFICATE-----\z})
          OpenSSL::X509::Certificate.new(block.strip)
        end
      rescue OpenSSL::OpenSSLError
        raise ArgumentError, message
      end

      def validate_key!(leaf, text)
        unless text.to_s.strip.match?(%r{\A-----BEGIN ((?:RSA |EC |DSA )?PRIVATE KEY)-----\r?\n[A-Za-z0-9+/=\r\n]+-----END \1-----\z})
          raise ArgumentError, 'Expected one unencrypted PEM private key'
        end
        key = OpenSSL::PKey.read(text.strip, '')
        raise ArgumentError, 'Expected a private key' unless key.respond_to?(:private?) && key.private?
        raise ArgumentError, 'Private key does not match certificate' unless leaf.check_private_key(key)
      rescue OpenSSL::OpenSSLError
        raise ArgumentError, 'Invalid PEM private key'
      end
    end
  end
end
