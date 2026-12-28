module Payments
  module Providers
    class UnknownProviderError < StandardError; end
    class GatewayError < StandardError; end

    def self.for(provider_name)
      key = provider_name.to_s.downcase
      adapter_class = registry[key]
      raise UnknownProviderError, "Unsupported payment provider: #{provider_name}" unless adapter_class

      adapter_class.is_a?(Class) ? adapter_class.new : adapter_class
    end

    def self.registry
      @registry ||= {
        "midtrans" => Payments::Providers::MidtransAdapter
      }
    end

    def self.register(provider_name, adapter)
      registry[provider_name.to_s.downcase] = adapter
    end

    def self.reset!
      @registry = nil
    end
  end
end
