# Sphinx configuration of the documentation, published at https://behat-magento-2-extension.readthedocs.io/
# The pages are Markdown files (MyST). Build locally with:
#   docker run --rm -v "$PWD":/app -w /app python:3.13-slim sh -c \
#     'pip install -q -r docs/requirements.txt && sphinx-build -W --keep-going docs docs/_build/html'

project = 'Behat Magento 2 Extension'
author = 'Tibor Kotosz'
copyright = 'Tibor Kotosz'

extensions = ['myst_parser']
source_suffix = {'.md': 'markdown'}
exclude_patterns = ['_build']

# headings get anchors, so pages can link to sections: [text](configuration.md#the-magento-setting)
myst_heading_anchors = 3

html_theme = 'sphinx_rtd_theme'
html_title = 'Behat Magento 2 Extension'
