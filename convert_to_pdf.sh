#!/bin/bash

echo "Converting blog post to PDF..."

# Check if pandoc is installed
if ! command -v pandoc &> /dev/null; then
    echo "Installing pandoc..."
    sudo apt-get update
    sudo apt-get install -y pandoc texlive-latex-base texlive-fonts-recommended
fi

# Convert to PDF with nice formatting
pandoc BLOG_POST.md -o BLOG_POST.pdf \
  --pdf-engine=pdflatex \
  --variable geometry:margin=1in \
  --variable fontsize=11pt \
  --variable documentclass=article \
  --toc \
  --highlight-style=tango \
  --standalone

echo "✅ PDF created: BLOG_POST.pdf"