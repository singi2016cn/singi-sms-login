# frozen_string_literal: true

module Jobs
  module SingiSmsLogin
    class PruneDeliveries < ::Jobs::Scheduled
      every 1.day

      def execute(_args = nil)
        ::SingiSmsLoginDelivery.prune_old!
      end
    end
  end
end
