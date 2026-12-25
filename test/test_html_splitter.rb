# frozen_string_literal: true

require "test_helper"

class TestHTMLSplitter < Minitest::Test
  def split(html, size: 1) = Prosemirror::HTML::Splitter.new(size).call(html)

  def test_cuts_between_top_level_elements
    assert_equal ["<p>a <b>b</b></p>", "\n<p>c</p>", "<hr>", "d<br/>", "<p>e</p>"],
      split("<p>a <b>b</b></p>\n<p>c</p><hr>d<br/><p>e</p>")
  end

  def test_pieces_have_at_least_the_size
    assert_equal ["<p>a</p><p>b</p>", "<p>c</p>"], split("<p>a</p><p>b</p><p>c</p>", size: 12)
  end

  def test_short_html_is_not_split
    assert_equal ["<p>a</p><p>b</p>"], split("<p>a</p><p>b</p>", size: 100)
  end

  def test_skips_quoted_attributes_comments_and_raw_text
    assert_equal [%(<p title="</p>">a</p>), "<!-- <p> -->", "<script></p><p></script>", "<p>b</p>"],
      split(%(<p title="</p>">a</p><!-- <p> --><script></p><p></script><p>b</p>))
  end

  def test_keeps_the_rest_whole_when_the_structure_is_unclear
    assert_equal ["<p>a</p>", "<ul><li>a<li>b</ul><p>c</p>"], split("<p>a</p><ul><li>a<li>b</ul><p>c</p>")
    assert_equal ["<p>a</p>", "</span><p>b</p>"], split("<p>a</p></span><p>b</p>")
    assert_equal ["<div><p>a</div><p>b</p>"], split("<div><p>a</div><p>b</p>")
  end

  # Herb closes them, where browsers would read what follows as their text.
  def test_self_closed_raw_text_tags_are_closed
    html = "<textarea/><p></textarea>x"

    assert_equal ["<textarea/>", "<p></textarea>x"], split(html)
    assert_equal "<p>x</p>", import_in_pieces(html).to_html
    assert_equal "<p>x</p>", Prosemirror.from_html(html).to_html
  end

  def test_keeps_the_rest_whole_after_an_unfinished_tag
    html = %(<p>a</p><script src="x" <br/><p>b</p><p>c</p>)

    assert_equal ["<p>a</p>", %(<script src="x" <br/><p>b</p><p>c</p>)], split(html)
    assert_equal Prosemirror.from_html(html).to_h, import_in_pieces(html).to_h
    assert_equal ["<p <br/>b</p><p>c</p>"], split("<p <br/>b</p><p>c</p>")
  end

  def test_keeps_the_rest_whole_after_an_unclosed_quote
    html = "<p>a</p><hr a=' <pre title='a>b'> x y"

    assert_equal ["<p>a</p>", "<hr a=' <pre title='a>b'> x y"], split(html)
    assert_equal Prosemirror.from_html(html).to_h, import_in_pieces(html).to_h
  end

  def test_reads_all_forms_of_attributes
    tags = [%(<p a b="1" c='2' d=3>), %(<p\n  a = "1"\n>), %(<p data-a:b.c="<b>" >), "<P A=1>", "<p a=/x?b=1&c=2>", %(<p a="1"b='2'c>)]

    tags.each { |tag| assert_equal ["#{tag}x</p>", "<hr a />", "y"], split("#{tag}x</p><hr a />y") }
  end

  def test_erb_is_not_split
    assert_equal ["<p>a</p><% if x %><p>b</p><% end %>"], split("<p>a</p><% if x %><p>b</p><% end %>")
  end

  def test_imports_the_same_document_in_pieces
    html = "<h2>Title</h2>\n<ul><li>a</li><li>b <b>c</b></li></ul>\ntext <i>more</i><p>é &amp; ü</p><pre> x\n y</pre>"
    whole = Prosemirror.from_html(html).to_h

    assert_equal 5, split(html).size
    assert_equal whole, import_in_pieces(html).to_h
  end

  private

  def import_in_pieces(html)
    splitter = Prosemirror::HTML::Splitter.new(1)
    Prosemirror::HTML::Splitter.stub(:new, ->(_size) { splitter }) { Prosemirror.from_html(html) }
  end
end
