# frozen_string_literal: true

module SanitizeDates
  extend ActiveSupport::Concern

  def sanitize_date(date)
    return date if date.is_a?(Date)

    DateValidator.parse(date)
  end
end
