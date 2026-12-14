# frozen_string_literal: true

require "rails_helper"

RSpec.describe TeacherInterface::UploadForm, type: :model do
  subject(:upload_form) do
    described_class.new(
      document:,
      original_attachment:,
      translated_attachment:,
      written_in_english:,
    )
  end

  let(:document) { create(:document, :identification) }
  let(:original_attachment) { nil }
  let(:translated_attachment) { nil }
  let(:written_in_english) { nil }

  it { is_expected.to validate_presence_of(:document) }

  describe "validations" do
    it { is_expected.to validate_absence_of(:written_in_english) }

    context "with a translatable document" do
      let(:document) { create(:document, :translatable) }

      it { is_expected.to allow_values(true, false).for(:written_in_english) }
    end
  end

  describe "#valid?" do
    subject(:valid?) { upload_form.valid? }

    context "with nil attachments" do
      it { is_expected.to be false }
    end

    context "with an original attachment" do
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      it { is_expected.to be true }
    end

    context "with an translated attachment" do
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end
      let(:translated_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      it { is_expected.to be true }
    end

    context "written_in_english 'No'" do
      let(:written_in_english) { "false" }
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      it { is_expected.to be false }
    end

    context "with an invalid content type" do
      let(:original_attachment) do
        fixture_file_upload("upload.txt", "text/plain")
      end

      it { is_expected.to be false }
    end

    context "with an invalid extension" do
      let(:original_attachment) do
        fixture_file_upload("upload.txt", "application/pdf")
      end

      it { is_expected.to be false }
    end

    context "with a large file" do
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      before do
        allow(original_attachment).to receive(:size).and_return(
          50 * 1024 * 1024,
        )
      end

      it { is_expected.to be false }
    end
  end

  describe "#save" do
    before { upload_form.save(validate: true) }

    context "with an original attachment" do
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      it "creates an upload" do
        expect(document.uploads.count).to eq(1)
        expect(document.uploads.first.translation).to be(false)
      end

      it "marks the document as complete" do
        expect(document.completed?).to be true
      end
    end

    context "with a translated attachment" do
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      let(:translated_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      it "creates two uploads" do
        expect(document.uploads.count).to eq(2)
        expect(document.uploads.second.translation).to be(true)
      end

      it "marks the document as complete" do
        expect(document.completed?).to be true
      end
    end

    context "when an error is raised" do
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end

      shared_examples_for "a timeout error" do
        before do
          allow(upload_form).to receive(:update_model).and_raise(timeout_error)
        end

        it "sets the timeout_error attribute" do
          expect(upload_form.save(validate: true)).to be false
          expect(upload_form.timeout_error).to be true
        end
      end

      context "with a Faraday::ConnectionFailed" do
        let(:timeout_error) { Faraday::ConnectionFailed.new(nil, nil) }

        it_behaves_like "a timeout error"
      end

      context "with a Faraday::TimeoutError" do
        let(:timeout_error) { Faraday::TimeoutError.new }

        it_behaves_like "a timeout error"
      end

      context "with a Net::ReadTimeout" do
        let(:timeout_error) { Net::ReadTimeout.new }

        it_behaves_like "a timeout error"
      end

      context "with a Net::WriteTimeout" do
        let(:timeout_error) { Net::WriteTimeout.new }

        it_behaves_like "a timeout error"
      end
    end
  end

  describe "#save without completeness validation" do
    subject(:save) { upload_form.save(validate: false) }

    it "allows saving without any attachments" do
      expect(save).to be true
      expect(document.uploads).to be_empty
    end

    context "with an unfinished translation step" do
      let(:document) { create(:document, :qualification_certificate) }
      let(:original_attachment) do
        fixture_file_upload("upload.pdf", "application/pdf")
      end
      let(:written_in_english) { false }

      it "saves the original without requiring the translation" do
        expect(save).to be true
        expect(document.uploads.pluck(:translation)).to eq([false])
      end

      it "still requires the translation when continuing" do
        expect(upload_form.save(validate: true)).to be false
        expect(
          upload_form.errors.added?(:translated_attachment, :blank),
        ).to be true
        expect(document.uploads).to be_empty
      end

      context "without a language answer" do
        let(:written_in_english) { nil }

        before do
          FeatureFlags::FeatureFlag.activate(:fetch_malware_scan_result)
        end

        it "saves the file and schedules its malware scan" do
          freeze_time do
            expect { save }.to have_enqueued_job(UpdateMalwareScanResultJob).at(
              2.seconds.from_now,
            )
          end

          expect(document.uploads.sole).to be_malware_scan_pending
        end
      end
    end

    context "when replacing a single-upload document with an invalid file" do
      let(:document) { create(:document, :signed_consent, :with_upload) }
      let(:original_attachment) do
        fixture_file_upload("upload.txt", "text/plain")
      end

      it "preserves the existing upload and its attachment" do
        existing_upload = document.uploads.sole

        expect(save).to be false
        expect(document.uploads.reload).to eq([existing_upload])
        expect(existing_upload.attachment).to be_attached
      end
    end

    %i[original_attachment translated_attachment].each do |attribute|
      context "with an invalid #{attribute}" do
        let(:attachment) do
          fixture_file_upload("upload.pdf", "application/pdf")
        end

        before { upload_form.public_send("#{attribute}=", attachment) }

        shared_examples "rejecting the supplied attachment" do
          it "returns the file error without persisting an upload or blob" do
            expect { expect(save).to be false }.not_to(
              change { [Upload.count, ActiveStorage::Blob.count] },
            )

            expect(upload_form.errors.added?(attribute, error)).to be true
          end
        end

        context "with a disallowed file type" do
          let(:attachment) { fixture_file_upload("upload.txt", "text/plain") }
          let(:error) { :invalid_content_type }

          it_behaves_like "rejecting the supplied attachment"
        end

        context "at the maximum file size" do
          let(:error) { :file_size_too_big }

          before do
            allow(attachment).to receive(:size).and_return(50.megabytes)
          end

          it_behaves_like "rejecting the supplied attachment"
        end

        context "with mismatched content and extension" do
          let(:error) { :mismatch_content_type }

          before do
            allow(attachment).to receive(:original_filename).and_return(
              "upload.png",
            )
          end

          it_behaves_like "rejecting the supplied attachment"
        end

        context "when PDF inspection reports encryption" do
          let(:error) { :encrypted_pdf }
          let(:validator) do
            described_class
              .validators_on(attribute)
              .find { |candidate| candidate.is_a?(FileUploadValidator) }
          end

          before do
            allow(validator).to receive(:`).and_return("Encrypted: yes\n")
          end

          it_behaves_like "rejecting the supplied attachment"
        end
      end
    end
  end
end
