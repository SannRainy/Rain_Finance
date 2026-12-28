module Payments
  module Providers
    class BaseAdapter
      def provider_name
        raise NotImplementedError
      end

      def verify_signature?(_payload)
        raise NotImplementedError
      end

      def event_id_for(_payload)
        raise NotImplementedError
      end

      def event_type_for(payload)
        payload["transaction_status"].to_s.presence || "unknown"
      end

      def order_id_for(payload)
        payload["order_id"].to_s
      end

      def create_payment_link(attempt:, invoice:)
        raise NotImplementedError
      end

      def fetch_status(order_id:)
        raise NotImplementedError
      end
    end
  end
end
