# frozen_string_literal: true

Audited.current_user_method = :current_staff

Rails.application.config.to_prepare do
  FeatureFlags::Feature.audited on: %i[create update destroy]
end
