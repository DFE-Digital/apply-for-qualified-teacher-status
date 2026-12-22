# frozen_string_literal: true

RSpec.shared_examples "an audited record" do |changes|
  it "creates an audit when saved" do
    record = subject
    record.save!

    expect(record.audits.last).to have_attributes(action: "create")
  end

  it "creates an audit when updated" do
    record = subject
    record.save!
    record.update!(changes)

    expect(record.audits.last).to have_attributes(action: "update")
  end

  it "creates an audit when destroyed" do
    record = subject
    record.save!
    record.destroy!

    expect(record.audits.last).to have_attributes(action: "destroy")
  end
end
