require "test_helper"
require "rake"

class UsersTasksTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("users:add")
  end

  test "users:add makes an account with the password typed twice" do
    assert_difference -> { User.count }, 1 do
      out = run_task("users:add", email: " Friend@Example.com ", input: "starlight1\nstarlight1\n")
      assert_match "Added the account", out
    end

    assert User.find_by!(email_address: "friend@example.com").authenticate("starlight1")
  end

  test "users:add refuses an address that is taken, and changes nothing on a mismatch or a short password" do
    assert_no_difference -> { User.count } do
      assert_match "already an account", run_task("users:add", email: users(:one).email_address, input: "", fails: true)
      assert_match "do not match", run_task("users:add", email: "new@example.com", input: "starlight1\nstarlight2\n", fails: true)
      assert_match "too short", run_task("users:add", email: "new@example.com", input: "short\nshort\n", fails: true)
    end
  end

  test "users:password sets a new password and signs the account out everywhere" do
    user = users(:one)
    user.sessions.create!

    run_task("users:password", email: user.email_address, input: "a-new-password\na-new-password\n")

    assert user.reload.authenticate("a-new-password")
    assert_empty user.sessions
  end

  test "users:password refuses an unknown account and an empty password" do
    user = users(:one)

    assert_match "no account", run_task("users:password", email: "nobody@example.com", input: "", fails: true)
    assert_no_changes -> { user.reload.password_digest } do
      assert_match "No password given", run_task("users:password", email: user.email_address, input: "\n\n", fails: true)
    end
  end

  test "both need EMAIL" do
    assert_match "EMAIL=", run_task("users:add", email: nil, input: "", fails: true)
  end

  private
    # Runs the task with EMAIL set and +input+ as standard input. Returns what it printed, including
    # the message it stopped with when +fails+ is true.
    def run_task(name, email:, input:, fails: false)
      original_email, original_stdin = ENV["EMAIL"], $stdin
      ENV["EMAIL"] = email
      $stdin = StringIO.new(input)
      message = nil

      out, err = capture_io do
        if fails
          message = assert_raises(SystemExit) { Rake::Task[name].execute }.message
        else
          Rake::Task[name].execute
        end
      end
      [ out, err, message ].compact.join
    ensure
      ENV["EMAIL"] = original_email
      $stdin = original_stdin
    end
end
