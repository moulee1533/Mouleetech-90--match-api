module Api
  module V1
    module Admin
      class SupportTicketsController < BaseController
        def index
          scope = SupportTicket.includes(:user).order(created_at: :desc)
          scope = scope.where(status: params[:status]) if params[:status].present?
          scope = scope.where(category: params[:category]) if params[:category].present?

          page = [ params[:page].to_i, 1 ].max
          per_page = params[:per_page].to_i
          per_page = 20 if per_page <= 0
          per_page = [ per_page, 100 ].min

          total = scope.count
          tickets = scope.offset((page - 1) * per_page).limit(per_page)

          render json: {
            data: tickets.map { |t| serialize(t) },
            meta: { page: page, per_page: per_page, total: total }
          }
        end

        def update
          ticket = SupportTicket.find(params[:id])
          if ticket.update(params.permit(:status, :admin_note))
            render json: { ticket: serialize(ticket) }
          else
            render json: { error: "Validation failed", details: ticket.errors.full_messages },
                   status: :unprocessable_content
          end
        end

        private

        def serialize(t)
          {
            id: t.id,
            category: t.category,
            subject: t.subject,
            message: t.message,
            status: t.status,
            admin_note: t.admin_note,
            created_at: t.created_at,
            updated_at: t.updated_at,
            user: {
              id: t.user.id,
              full_name: t.user.full_name,
              phone: t.user.phone
            }
          }
        end
      end
    end
  end
end
