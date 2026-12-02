# frozen_string_literal: true

require "csv"

module SingiSmsLogin
  module Admin
    class DeliveriesController < ::Admin::AdminController
      requires_plugin PLUGIN_NAME

      skip_before_action :check_xhr

      DEFAULT_LIMIT = 50
      MAX_LIMIT = 100

      def index
        limit = (params[:limit].presence || DEFAULT_LIMIT).to_i.clamp(1, MAX_LIMIT)
        logs = filtered_logs
        logs = logs.where("id < ?", positive_integer!(:cursor)) if params[:cursor].present?
        logs = logs.recent_first.limit(limit + 1).to_a

        has_more = logs.length > limit
        logs = logs.first(limit)

        render json: {
                 deliveries: serialize_data(logs, SingiSmsLoginDeliverySerializer, root: false),
                 meta: {
                   has_more: has_more,
                   next_cursor: has_more ? logs.last&.id : nil,
                 },
               }
      end

      def export
        csv =
          CSV.generate do |csv|
            csv << %w[
              id
              created_at
              phone
              country_code
              provider
              status
              error_message
              ip_address
              user_id
            ]

            filtered_logs.recent_first.find_each do |log|
              csv << [
                log.id,
                log.created_at,
                log.phone,
                log.country_code,
                log.provider,
                log.status,
                log.error_message,
                log.ip_address,
                log.user_id,
              ]
            end
          end

        send_data "\uFEFF#{csv}",
                  filename: "singi-sms-login-deliveries-#{Date.current.iso8601}.csv",
                  type: "text/csv",
                  disposition: "attachment"
      end

      private

      def filtered_logs
        logs = SingiSmsLoginDelivery.all
        logs = logs.with_phone(params[:phone])
        logs = logs.with_status(params[:status])
        logs = logs.with_provider(params[:provider])

        start_date = parse_date(:start_date)
        end_date = parse_date(:end_date)
        logs = logs.where("created_at >= ?", start_date) if start_date
        logs = logs.where("created_at <= ?", end_date) if end_date
        logs
      end

      def parse_date(key)
        return if params[key].blank?

        Time.zone.parse(params[key])
      rescue ArgumentError
        nil
      end
    end
  end
end
