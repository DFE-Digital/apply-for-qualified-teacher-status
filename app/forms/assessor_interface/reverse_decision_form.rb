# frozen_string_literal: true

class AssessorInterface::ReverseDecisionForm
  include ActiveModel::Model
  include ActiveModel::Attributes

  attr_accessor :assessment, :user

  validates :assessment, presence: true
  validates :user, presence: true

  attribute :reverse, :boolean
  validates :reverse, inclusion: [true, false]

  def save
    return false unless valid?

    RollbackAssessment.call(assessment:, user:) if reverse

    true
  end
end
