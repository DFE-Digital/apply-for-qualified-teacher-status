# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotInFutureDateValidator do
  subject(:model) { Validatable.new }

  before do
    stub_const("Validatable", Class.new).class_eval do
      include ActiveModel::Validations
      attr_accessor :date
      validates :date, date: true, not_in_future_date: true
    end
    model.date = date
    model.valid?
  end

  context "with a past date" do
    let(:date) { { 1 => 2000, 2 => 1, 3 => 1 } }

    it "has no errors" do
      expect(model.errors[:date]).to be_empty
    end
  end

  context "with today's date" do
    let(:hour) { 12 }
    let(:date) do
      { 1 => Date.current.year, 2 => Date.current.month, 3 => Date.current.day }
    end

    around do |example|
      travel_to(Time.zone.local(2026, 7, 23, hour)) { example.run }
    end

    it "has no errors" do
      expect(model.errors[:date]).to be_empty
    end

    context "at midnight" do
      let(:hour) { 0 }

      it "still has no errors" do
        expect(model.errors[:date]).to be_empty
      end
    end
  end

  context "with a future date" do
    let(:date) { { 1 => 3000, 2 => 1, 3 => 1 } }

    it "has the existing future-date error" do
      expect(model.errors[:date]).to eq(["can't be in the future"])
    end
  end

  context "with tomorrow's date" do
    let(:date) do
      tomorrow = Date.current.tomorrow
      { 1 => tomorrow.year, 2 => tomorrow.month, 3 => tomorrow.day }
    end

    it "has the existing future-date error" do
      expect(model.errors[:date]).to eq(["can't be in the future"])
    end
  end

  context "with an invalid calendar date" do
    let(:date) { { 1 => 3000, 2 => 2, 3 => 30 } }

    it "only has a calendar-validity error" do
      expect(model.errors[:date]).to eq(["is invalid"])
    end
  end

  context "with an incomplete date" do
    let(:date) { { 1 => 3000, 2 => nil, 3 => 1 } }

    it "only has a missing-date error" do
      expect(model.errors[:date]).to eq(["can't be blank"])
    end
  end
end
