require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_session_path
    assert_response :success
  end

  test "new links to password reset only when the server can send mail" do
    get new_session_path
    assert_select "a[href=?]", new_password_path

    with_mail(false) do
      get new_session_path
      assert_select "a[href=?]", new_password_path, count: 0
    end
  end

  test "with sign-ups closed and no mail, no empty line of links is left under the form" do
    with_signups(false) do
      with_mail(false) do
        get new_session_path
        assert_select "main p.text-sm", count: 0
      end
    end

    get new_session_path
    assert_select "main p.text-sm", count: 1
  end

  test "create with valid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to root_path
    assert cookies[:session_id]
  end

  test "create with invalid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "wrong" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "destroy" do
    sign_in_as(User.take)

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end
end
