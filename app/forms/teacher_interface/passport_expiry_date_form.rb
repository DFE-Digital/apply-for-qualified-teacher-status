# frozen_string_literal: true

module TeacherInterface
  class PassportExpiryDateForm < BaseForm
    include ActiveRecord::AttributeAssignment
    include SanitizeDates

    attr_accessor :application_form
    attribute :passport_expiry_date
    attribute :passport_country_of_issue_code

    validates :application_form, presence: true
    validates :passport_expiry_date, date: true
    validates :passport_country_of_issue_code, presence: true

    def update_model
      application_form.update!(
        passport_expiry_date: sanitize_date(passport_expiry_date),
        passport_country_of_issue_code:,
      )
    end

    def expiry_date_in_the_past?
      date =
        if passport_expiry_date.is_a?(Date)
          passport_expiry_date
        else
          DateValidator.parse(passport_expiry_date)
        end

      date.present? && date < Date.current
    end
  end
end
