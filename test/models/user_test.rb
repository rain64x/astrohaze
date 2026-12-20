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

  test "refuses an email address longer than 254 characters" do
    user = User.new(email_address: "#{"a" * 243}@example.com", password: "starlight1")

    assert_not user.valid?
    assert_includes user.errors[:email_address], "is too long (maximum is 254 characters)"
    assert User.new(email_address: "#{"a" * 242}@example.com", password: "starlight1").valid?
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
