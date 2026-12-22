# frozen_string_literal: true

class NotInFutureDateValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, value)
    date = DateValidator.parse(value)
    return if date.nil?

    record.errors.add(attribute, :future) if date >= Time.zone.now
  end
end
