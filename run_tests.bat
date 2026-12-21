@echo off
if not defined GODOT_EXE set "GODOT_EXE=godot"
cd /D "%~dp0project"
"%GODOT_EXE%" --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/ -gprefix=test_ -gexit %*
