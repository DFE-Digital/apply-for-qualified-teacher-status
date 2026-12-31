# frozen_string_literal: true

module Pagination
  class Component < ApplicationComponent
    def initialize(pagy:)
      super()
      @pagy = pagy
    end

    attr_reader :pagy

    def render?
      pagy.present? && pagy.count.positive? && pagy.in.positive?
    end

    def summary_text
      I18n.t(
        "components.pagination.summary",
        from: pagy.from,
        to: pagy.to,
        count: pagy.count,
      )
    end
  end
end
