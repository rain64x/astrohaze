require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "home renders the landing page inside the app layout" do
    get root_url

    assert_response :success
    assert_select "html[data-theme=nightsky]"
    assert_select "h1", /birth chart/i
    assert_select "header a[href=?]", root_path, text: /Astrohaze/
    assert_select "button[data-action='theme#toggle'][aria-label]"
    assert_select "footer", /AGPL-3.0/
    assert_select "footer a[href*='astro.com/swisseph']"
  end

  test "home shows no toast when there is no flash message" do
    get root_url

    assert_select "#flash.top-16", true, "the toast area must sit below the navbar, or it covers the Sign out button"
    assert_select "#flash .alert", count: 0
  end
end
