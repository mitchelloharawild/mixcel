// Adapted from readxl (https://github.com/tidyverse/readxl), src/zip.h
// Copyright Posit, PBC. MIT licence; see LICENSE.note.

#pragma once

#include <string>

#include "rapidxml/rapidxml.h"

std::string zip_buffer(const std::string& zip_path, const std::string& file_path);
bool zip_has_file(const std::string& zip_path, const std::string& file_path);
