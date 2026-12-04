# frozen_string_literal: true

require "csv"

module SingiSmsLogin
  module Admin
    class DeliveriesController < ::Admin::AdminController
      requires_plugin PLUGIN_NAME

      skip_before_action :check_xhr

      DEFAULT_LIMIT = 50
      MAX_LIMIT = 100
      MAX_CURSOR = 2**63 - 1
      MAX_PHONE_LENGTH = 30

      def index
        limit = page_limit
        logs = filtered_logs
        logs = logs.where("id < ?", cursor) if params[:cursor].present?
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
          CSV.generate do |rows|
            rows << %w[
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

            filtered_logs.find_each(order: :desc) do |log|
              rows << [
                log.id,
                log.created_at.iso8601,
                log.phone,
                log.country_code,
                log.provider,
                log.status,
                csv_safe(log.error_message),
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

      def destroy
        count = SingiSmsLoginDelivery.delete_all
        render json: { deleted: count }
      end

      private

      # Spreadsheet apps evaluate cells starting with these characters as formulas.
      def csv_safe(value)
        string = value.to_s
        string.match?(/\A[=+\-@\t\r]/) ? "'#{string}" : string
      end

      def filtered_logs
        logs = SingiSmsLoginDelivery.all
        logs = logs.with_phone(params[:phone].to_s.first(MAX_PHONE_LENGTH))
        logs = logs.with_status(params[:status])
        logs = logs.with_provider(params[:provider])
        logs = logs.created_from(parse_time(:start_date))
        logs = logs.created_until(parse_time(:end_date, end_of_day: true))
        logs
      end

      def page_limit
        (params[:limit].presence || DEFAULT_LIMIT).to_i.clamp(1, MAX_LIMIT)
      end

      def cursor
        value = Integer(params[:cursor].to_s, exception: false)
        if value.blank? || value <= 0 || value > MAX_CURSOR
          raise Discourse::InvalidParameters.new(:cursor)
        end

        value
      end

      def parse_time(key, end_of_day: false)
        raw = params[key]
        return if raw.blank?

        time = Time.zone.parse(raw.to_s)
        return if time.nil?

        if end_of_day && !raw.to_s.match?(/\d{2}:\d{2}/)
          time.end_of_day
        else
          time
        end
      rescue ArgumentError, TypeError
        nil
      end
    end
  end
end
