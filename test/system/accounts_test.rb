require "application_system_test_case"

class AccountsTest < ApplicationSystemTestCase
  test "signing up, signing out and signing back in" do
    visit root_path
    click_on "Create your chart"

    fill_in "Email address", with: "stargazer@example.com"
    fill_in "Password", with: "starlight1"
    fill_in "Repeat password", with: "starlight1"
    click_button "Sign up"

    assert_text "Welcome to Astrohaze."
    assert_text "stargazer@example.com"

    click_on "Sign out"
    assert_selector "h1", text: "Sign in"

    fill_in "Email address", with: "stargazer@example.com"
    fill_in "Password", with: "starlight1"
    click_button "Sign in"

    assert_text "stargazer@example.com"
  end

  test "the theme switcher changes the theme and remembers it" do
    visit root_path
    assert_selector "html[data-theme=nightsky]"

    click_on "Switch between dark and light theme"
    assert_selector "html[data-theme=light]"

    visit root_path
    assert_selector "html[data-theme=light]"
  end
end
