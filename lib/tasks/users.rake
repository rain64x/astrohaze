# Accounts from the command line, for when sign-ups are closed or a password is forgotten and the
# server cannot send mail:
#
#   docker compose exec web bin/rails users:add EMAIL=friend@example.com
#   docker compose exec web bin/rails users:password EMAIL=you@example.com
#
# Both ask for the password twice and do not show it, so it stays out of the shell history and the
# process list. Without a terminal they read the two answers as lines from standard input.
require "io/console"

module UserTasks
  module_function

  def email
    ENV["EMAIL"].to_s.strip.presence || abort("Say which account, for example: EMAIL=you@example.com")
  end

  def password(input: $stdin, output: $stderr)
    first = ask("Password: ", input, output)
    abort "The two passwords do not match. Nothing was changed." unless ask("Repeat password: ", input, output) == first
    first
  end

  def ask(prompt, input, output)
    output.print prompt
    line = input.tty? ? input.noecho(&:gets).tap { output.puts } : input.gets
    line.to_s.chomp.presence || abort("No password given. Nothing was changed.")
  end

  def save(user, done)
    abort "#{user.errors.full_messages.to_sentence}. Nothing was changed." unless user.save

    puts done
  end
end

namespace :users do
  desc "Add an account, asking for its password: bin/rails users:add EMAIL=friend@example.com"
  task add: :environment do
    email = UserTasks.email
    abort "There is already an account for #{email}." if User.exists?(email_address: email)

    UserTasks.save User.new(email_address: email, password: UserTasks.password), "Added the account #{email}."
  end

  desc "Set a new password for an account, and sign it out everywhere: bin/rails users:password EMAIL=you@example.com"
  task password: :environment do
    email = UserTasks.email
    user = User.find_by(email_address: email) || abort("There is no account for #{email}.")

    user.password = UserTasks.password
    UserTasks.save user, "Set a new password for #{user.email_address}."
    user.sessions.destroy_all
  end
end
