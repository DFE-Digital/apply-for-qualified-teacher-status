# frozen_string_literal: true

RSpec.shared_examples "an audited record" do
  it "creates an audit when saved" do
    record = subject
    record.save!

    expect(record.audits.last).to have_attributes(action: "create")
  end
end
