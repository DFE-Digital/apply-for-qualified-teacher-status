# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssessorInterface::UploadsController, type: :controller do
  let(:staff) { create(:staff, :with_assess_permission) }
  let(:application_form) { create(:application_form) }

  before { sign_in staff, scope: :staff }

  describe "GET show" do
    subject(:perform) do
      get :show, params: { document_id: document.id, id: upload.id }
    end

    let(:document) { create(:document, documentable: application_form) }
    let(:upload) { create(:upload, :clean, document:) }

    context "when the upload is present and user is authenticated" do
      it "renders the upload" do
        perform
        expect(response.status).to eq(200)
      end

      it "sends the blob stream" do
        perform
        expect(response.body).to eq(upload.attachment.blob.download)
      end
    end

    %i[
      application_form
      qualification
      further_information_request_item
      consent_request
      qualification_request
      decision_review_request
    ].each do |documentable_type|
      context "when the document belongs to a #{documentable_type}" do
        let(:document) do
          create(:document, documentable: create(documentable_type))
        end

        it "authorises the owning application before streaming the upload" do
          expect(AssessorInterface::ApplicationFormPolicy).to receive(
            :new,
          ).with(staff, document.application_form).and_call_original

          perform

          expect(response.status).to eq(200)
          expect(response.body).to eq(upload.attachment.blob.download)
        end
      end
    end

    context "when the application is assigned to another assessor" do
      let(:application_form) do
        create(
          :application_form,
          assessor: create(:staff, :with_assess_permission),
        )
      end

      it "streams the upload to the signed-in assessor" do
        perform
        expect(response.status).to eq(200)
        expect(response.body).to eq(upload.attachment.blob.download)
      end
    end

    context "when the upload belongs to a different document" do
      let(:upload) { create(:upload, :clean) }

      it "does not stream the upload" do
        expect(controller).not_to receive(:send_blob_stream)
        expect { perform }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context "when the upload is not found" do
      before do
        allow(controller).to receive(:send_blob_stream).and_raise(
          ActiveStorage::FileNotFoundError,
        )
      end

      it "renders not found" do
        perform
        expect(response.status).to eq(404)
      end
    end

    context "when the upload times out" do
      before do
        allow(controller).to receive(:send_blob_stream).and_raise(
          Faraday::TimeoutError,
        )
      end

      it "renders internal server error" do
        perform
        expect(response.status).to eq(500)
      end
    end

    context "when the user session times out" do
      before { sign_out staff }

      it "redirects to the Entra ID authentication path" do
        perform
        expect(response).to redirect_to("/staff/auth/entra_id")
      end
    end

    context "when the user is not authorised" do
      let(:staff) { create(:staff, :with_assess_permission, archived: true) }

      it "returns unauthorized" do
        expect(controller).not_to receive(:send_blob_stream)
        expect { perform }.to raise_error(Pundit::NotAuthorizedError)
      end
    end

    context "when the upload malware scan is not clean" do
      let(:upload) { create(:upload, :suspect, document:) }

      it "responds with information about the malware scan" do
        perform
        expect(response.status).to eq(403)
      end
    end
  end
end
