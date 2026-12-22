require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_password_path
    assert_response :success
  end

  test "create" do
    post passwords_path, params: { email_address: @user.email_address }
    assert_enqueued_email_with PasswordsMailer, :reset, args: [ @user ]
    assert_redirected_to new_session_path

    follow_redirect!
    assert_notice "reset instructions sent"
  end

  test "create for an unknown user redirects but sends no mail" do
    post passwords_path, params: { email_address: "missing-user@example.com" }
    assert_enqueued_emails 0
    assert_redirected_to new_session_path

    follow_redirect!
    assert_notice "reset instructions sent"
  end

  test "edit" do
    get edit_password_path(@user.password_reset_token)
    assert_response :success
  end

  test "edit with invalid password reset token" do
    get edit_password_path("invalid token")
    assert_redirected_to new_password_path

    follow_redirect!
    assert_notice "reset link is invalid"
  end

  test "update" do
    assert_changes -> { @user.reload.password_digest } do
      put password_path(@user.password_reset_token), params: { password: "new-password", password_confirmation: "new-password" }
      assert_redirected_to new_session_path
    end

    follow_redirect!
    assert_notice "Password has been reset"
  end

  test "update with non matching passwords" do
    token = @user.password_reset_token
    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "no", password_confirmation: "match" }
      assert_redirected_to edit_password_path(token)
    end

    follow_redirect!
    assert_notice "doesn't match"
  end

  test "update with a blank password changes nothing and keeps sessions" do
    token = @user.password_reset_token
    @user.sessions.create!

    assert_no_changes -> { [ @user.reload.password_digest, @user.sessions.count ] } do
      put password_path(token), params: { password: "", password_confirmation: "" }
      assert_redirected_to edit_password_path(token)
    end

    follow_redirect!
    assert_notice "Password can't be blank"
  end

  test "update with a password that is too short" do
    token = @user.password_reset_token
    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "short", password_confirmation: "short" }
      assert_redirected_to edit_password_path(token)
    end

    follow_redirect!
    assert_notice "Password is too short"
  end

  test "without mail, the reset pages redirect to sign in and send nothing" do
    with_mail(false) do
      get new_password_path
      assert_redirected_to new_session_path

      post passwords_path, params: { email_address: @user.email_address }
      assert_enqueued_emails 0
      assert_redirected_to new_session_path
      follow_redirect!
      assert_select "#flash .alert-error", /not set up on this server/

      get edit_password_path(@user.password_reset_token)
      assert_redirected_to new_session_path

      assert_no_changes -> { @user.reload.password_digest } do
        put password_path(@user.password_reset_token), params: { password: "new-password", password_confirmation: "new-password" }
      end
    end
  end

  test "the reset mail comes from the configured sender" do
    assert_equal [ MailSettings.from ], PasswordsMailer.reset(@user).from
  end

  private
    def assert_notice(text)
      assert_select "div", /#{text}/
    end
end
