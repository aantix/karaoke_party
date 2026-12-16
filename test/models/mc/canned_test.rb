require "test_helper"

class Mc::CannedTest < ActiveSupport::TestCase
  setup do
    @party = parties(:danas)
    @performance = sign_up_singer(@party, "Jim")
  end

  test "every stock line fills in cleanly" do
    (Mc::Canned::INTROS + Mc::Canned::ROASTS + Mc::Canned::KUDOS + Mc::Canned::TICKERS).each do |template|
      line = format(template, singer: "Jim", song: "Dancing Queen")
      assert_no_match(/%\{/, line)
    end
  end

  test "a stock verdict has everything the screen needs" do
    verdict = Mc::Canned.verdict(@performance)
    %w[headline roast award score ticker effect emojis colors banner].each { |key| assert verdict[key].present?, "missing #{key}" }
    assert_equal "roast", verdict["mode"]
    assert_includes Performance::EFFECTS, verdict["effect"]
    assert_match(/\A[\d.]+\/10\z/, verdict["score"])
    assert_operator verdict["award"].split.size, :<=, 5
  end

  test "with roasts off the stock verdict is a compliment" do
    @party.update!(roasts_enabled: false)
    verdict = Mc::Canned.verdict(@performance)
    assert_equal "kudos", verdict["mode"]
    assert_includes Mc::Canned::KUDOS_HEADLINES, verdict["headline"]
  end

  test "stock lines are short enough to land" do
    (Mc::Canned::INTROS + Mc::Canned::ROASTS + Mc::Canned::KUDOS + Mc::Canned::BANTER).each do |line|
      assert_operator line.split.size, :<=, 22, "too wordy: #{line}"
    end
  end

  test "there is plenty of variety" do
    assert_operator Mc::Canned::ROASTS.uniq.size, :>=, 20
    assert_operator Mc::Canned::INTROS.uniq.size, :>=, 12
    assert_operator Mc::Canned::BANTER.uniq.size, :>=, 15
  end
end
