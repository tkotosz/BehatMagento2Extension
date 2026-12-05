# Sphinx configuration of the documentation, published at https://behat-magento-2-extension.readthedocs.io/
# The pages are Markdown files (MyST). Build locally with:
#   docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD":/app -w /app python:3.13-slim sh -c \
#     'pip install -q --user -r docs/requirements.txt && python -m sphinx -W --keep-going docs docs/_build/html'

project = 'Behat Magento 2 Extension'
author = 'Tibor Kotosz'
copyright = 'Tibor Kotosz'

extensions = ['myst_parser']
source_suffix = {'.md': 'markdown'}
exclude_patterns = ['_build']

# headings get anchors, so pages can link to sections: [text](configuration.md#the-magento-setting)
myst_heading_anchors = 3

html_theme = 'shibuya'
html_theme_options = {
    'github_url': 'https://github.com/tkotosz/BehatMagento2Extension',
}

# Highlight PHP snippets that don't start with <?php (Pygments' PHP lexer needs that tag, or startinline)
highlight_options = {
    'php': {'startinline': True},
}
html_title = 'Behat Magento 2 Extension'
