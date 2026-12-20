require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  VALID = { email_address: "new@example.com", password: "starlight1", password_confirmation: "starlight1" }.freeze

  test "new shows the sign-up form" do
    get new_registration_path

    assert_response :success
    assert_select "form[action=?]", registration_path
    assert_select "input[name='user[email_address]']"
  end

  test "create makes the account, signs it in and greets the user" do
    assert_difference -> { User.count }, 1 do
      post registration_path, params: { user: VALID }
    end

    assert_redirected_to root_path
    assert cookies[:session_id]
    follow_redirect!
    assert_select "#flash .alert-success", /Welcome/
    assert_select "#flash .alert[data-turbo-temporary]", true, "a toast must not come back from Turbo's page cache"
    assert_select "header", /new@example.com/
  end

  test "create with invalid details shows the errors and creates nothing" do
    assert_no_difference -> { User.count } do
      post registration_path, params: { user: VALID.merge(password: "short", password_confirmation: "other") }
    end

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /Password is too short/
    assert_select "[role=alert]", /doesn't match/
    assert_nil cookies[:session_id]
  end

  test "create rejects an email address that is already taken, whatever its case" do
    assert_no_difference -> { User.count } do
      post registration_path, params: { user: VALID.merge(email_address: " ONE@example.com") }
    end

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /already been taken/
  end

  test "create ignores attributes outside the sign-up form" do
    post registration_path, params: { user: VALID.merge(id: 999_999) }

    assert_not_equal 999_999, User.find_by!(email_address: "new@example.com").id
  end

  test "sign-up is rate limited per address, counting failed attempts too" do
    9.times do |i|
      post registration_path, params: { user: VALID.merge(email_address: "user#{i}@example.com", password_confirmation: "typo") }
    end

    assert_difference -> { User.count }, 1 do
      post registration_path, params: { user: VALID.merge(email_address: "tenth@example.com") }
    end

    assert_no_difference -> { User.count } do
      post registration_path, params: { user: VALID.merge(email_address: "eleventh@example.com") }
    end
    assert_redirected_to new_registration_path
    follow_redirect!
    assert_select "#flash .alert-error", /Too many sign-up attempts/
  end

  test "with sign-ups closed, the form and create redirect to sign in" do
    with_signups(false) do
      get new_registration_path
      assert_redirected_to new_session_path

      assert_no_difference -> { User.count } do
        post registration_path, params: { user: VALID }
      end
      assert_redirected_to new_session_path
      follow_redirect!
      assert_select "#flash .alert-error", /Sign-ups are closed/
    end
  end

  test "with sign-ups closed, sign-up links are hidden" do
    with_signups(false) do
      get root_path
      assert_select "a[href=?]", new_registration_path, count: 0

      get new_session_path
      assert_select "a[href=?]", new_registration_path, count: 0
    end
  end

  test "with sign-ups open, the landing page and sign-in page link to sign-up" do
    get root_path
    assert_select "main a[href=?]", new_registration_path, text: "Create your chart"

    get new_session_path
    assert_select "a[href=?]", new_registration_path
  end
end
