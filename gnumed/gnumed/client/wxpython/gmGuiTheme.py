# -*- coding: utf-8 -*-
"""GNUmed GUI themeing support

https://www.cosmiclearn.com/wxpython/system-settings.php

Themeing covers several aspects:

Redshift

	Fade into a reddish overall appearance as night closes
	in helping to adjust to chronobiology.

Theme

	Styling of a GUI including color choices for widget
	elements.

Light/Dark mode

	Adapt visibility to ambient lighting conditions. In dark
	surroundings bright themes force undue light/dark
	accomodation of the pupils as the gaze is move to/fro a
	display. A dark theme prevents that.

"""
# ========================================================================
# SPDX-License-Identifier: GPL-2.0-or-later
__author__  = "K. Hilbert <Karsten.Hilbert@gmx.net>"
__license__ = "GPL v2 or later (details at https://www.gnu.org)"

import logging
import sys

import wx

# setup translation
if __name__ == '__main__':
	sys.path.insert(0, '../../')
	_ = lambda x:x
else:
	try: _		# do we already have _() ?
	except NameError:
		from Gnumed.pycommon import gmI18N
		gmI18N.activate_locale()
		gmI18N.install_domain()
from Gnumed.pycommon import gmTools
from Gnumed.pycommon import gmLog

_log = logging.getLogger('gm.theme')

__IS_DARK_THEME:bool=None	# hash detection, requires client restart for dark/ligth theme change
__THEME_COLORS = None

#======================================================================
def log_syscolors():
	col_db = wx.ColourDatabase()
	sys_color_names = [ c for c in dir(wx) if c.startswith('SYS_COL') ]
	sys_color_lines = []
	for sys_color_name in sys_color_names:
		wx.Yield()
		sys_color_id = getattr(wx, sys_color_name)
		sys_color = wx.SystemSettings.GetColour(sys_color_id)
		col_name = col_db.FindName(sys_color)
		if col_name:
			sys_color_lines.append('wx.%s (id %s): "%s" %s' % (sys_color_name, sys_color_id, col_name, sys_color))
		else:
			sys_color_lines.append('wx.%s (id %s): %s' % (sys_color_name, sys_color_id, sys_color))
	gmLog.log_multiline (
		level = logging.DEBUG,
		message = 'current system colors:',
		text = '\n'.join(sys_color_lines)
	)

#======================================================================
def is_probably_dark_theme():
	global __IS_DARK_THEME
	if __IS_DARK_THEME is not None:
		return __IS_DARK_THEME

	bg_colour = wx.SystemSettings.GetColour(wx.SYS_COLOUR_WINDOW)
	# detect if light/dark color
	brightness = (bg_colour.Red() * 299 + bg_colour.Green() * 587 + bg_colour.Blue() * 114) / 1000
	__IS_DARK_THEME = (brightness < 128)		# dark background/theme ?
	_log.debug('wx.SYS_COLOUR_WINDOW brightness: %s', brightness)
	_log.debug('considered dark theme: %s (brightness < 128)', __IS_DARK_THEME)
	return __IS_DARK_THEME

#-------------------------------------------------------------------------
def init_themed_colors():
	global __THEME_COLORS 
	if __THEME_COLORS:
		return

	__THEME_COLORS = {
		'light': {
			'background': {
				'valid_input_field': wx.SystemSettings.GetColour(wx.SYS_COLOUR_WINDOW),
				'invalid_input_field': wx.Colour('pink'),
				'partially_invalid_input_field': wx.Colour('yellow'),
				'focussed_input_field': wx.Colour('light yellow'),
				'abnormal_measurement_cell': wx.Colour('pale turquoise')
			},
			'foreground': {}
		},
		'dark': {
			'background': {
				'valid_input_field': wx.SystemSettings.GetColour(wx.SYS_COLOUR_WINDOW),
				'invalid_input_field': wx.Colour('indian red'),
				'partially_invalid_input_field': wx.Colour('navy'),
				'focussed_input_field': wx.Colour(69, 69, 69),		# a dark-ish gray, white text comfortably visible
				'abnormal_measurement_cell': wx.Colour('steel blue')		# dark-ish light blue (?)
				# 'abnormal_measurement_cell': wx.Colour('slate blue')	# light-ish violet
			},
			'foreground': {}
		}
	}
	_log.debug('light theme:')
	_log.debug(__THEME_COLORS['light'])
	_log.debug('dark theme:')
	_log.debug(__THEME_COLORS['dark'])
	log_syscolors()

#-------------------------------------------------------------------------
def get_themed_bg_color(color_use:str) -> wx.Colour:
	theme = 'dark' if is_probably_dark_theme() else 'light'
	return __THEME_COLORS[theme]['background'][color_use]

#======================================================================
if __name__ == '__main__':

	if len(sys.argv) < 2:
		sys.exit()

	if sys.argv[1] != 'test':
		sys.exit()

	del _			# setup a real translation
	from Gnumed.pycommon import gmI18N
	gmI18N.activate_locale()
	gmI18N.install_domain(domain = 'gnumed', prefer_local_catalog = True)

	from Gnumed.wxpython import gmGuiTest
	#------------------------------------------------------------------
	def test_is_probably_dark_theme():
		frame = gmGuiTest.setup_widget_test_env(patient = None)
		init_themed_colors()
		print(frame)
		print(is_probably_dark_theme())
		print(is_probably_dark_theme())

	#------------------------------------------------------------------
	test_is_probably_dark_theme()
