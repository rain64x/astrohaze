class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  before_action :require_open_signups
  # Every submit counts, including ones that fail validation, so the limit leaves room for typos.
  rate_limit to: 10, within: 1.hour, only: :create,
    with: -> { redirect_to new_registration_path, alert: "Too many sign-up attempts from this address. Try again later." }

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      start_new_session_for @user
      redirect_to root_path, notice: "Welcome to Astrohaze."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def user_params
      params.expect(user: %i[ email_address password password_confirmation ])
    end

    def require_open_signups
      return if Rails.configuration.x.allow_signups

      redirect_to new_session_path, alert: "Sign-ups are closed on this server."
    end
end
