require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "requires a well-formed, unique email address" do
    assert_not User.new(email_address: "", password: "starlight1").valid?
    assert_not User.new(email_address: "not-an-email", password: "starlight1").valid?
    assert_not User.new(email_address: users(:one).email_address.upcase, password: "starlight1").valid?
    assert User.new(email_address: "fresh@example.com", password: "starlight1").valid?
  end

  test "requires a password of at least 8 characters" do
    user = User.new(email_address: "fresh@example.com", password: "seven77")

    assert_not user.valid?
    assert_includes user.errors[:password], "is too short (minimum is 8 characters)"
  end

  test "can be updated without giving the password again" do
    assert users(:one).update(email_address: "renamed@example.com")
  end
end
