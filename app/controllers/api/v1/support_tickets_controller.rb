module Api
  module V1
    class SupportTicketsController < ApplicationController
      before_action :authenticate_user!

      def index
        tickets = SupportTicket.where(user_id: current_user.id).order(created_at: :desc).limit(30)
        render json: { tickets: tickets.map { |t| serialize(t) } }
      end

      def create
        ticket = SupportTicket.new(ticket_params.merge(user_id: current_user.id, status: "open"))
        if ticket.save
          render json: {
            ticket: serialize(ticket),
            message: "Thank you! Our support team will reach out to you soon."
          }, status: :created
        else
          render json: { error: "Validation failed", details: ticket.errors.full_messages },
                 status: :unprocessable_content
        end
      end

      private

      def ticket_params
        params.permit(:category, :subject, :message)
      end

      def serialize(t)
        {
          id: t.id,
          category: t.category,
          subject: t.subject,
          message: t.message,
          status: t.status,
          created_at: t.created_at
        }
      end
    end
  end
end
