-- Uninstall MTILT Suite: the suite's uninstaller, in windows.
--
-- make-pkg compiles this with osacompile into "Uninstall MTILT Suite.app",
-- puts tools/mac-uninstall in the app's Resources, and the installer package
-- puts the app in the MTILT Suite folder of Applications (/Applications for
-- everyone, ~/Applications for you only). Every question is asked here; the
-- work is mac-uninstall's: it finds the suite's pieces in both places, and
-- moves what is chosen to the Trash (never deletes), with Finder asking for an
-- administrator's password for what was installed for everyone.
--
-- What it offers:
--   Remove...              pieces, one place at a time ("Flue, for everyone"),
--                          and the library (takes, styles, choices)
--   Clean Up Duplicates... pieces installed in both places: keep the newest
--                          copy of each, or choose which copy stays
-- Plain ASCII on purpose, so osacompile reads it the same on every Mac.

property appTitle : "Uninstall MTILT Suite"

on run
	set tool to POSIX path of (path to resource "mac-uninstall")
	repeat
		set scan to my readInstalled(tool)
		set installed to item 1 of scan
		set libraryPaths to item 2 of scan
		if (count of installed) is 0 and (count of libraryPaths) is 0 then
			display dialog "None of the MTILT Suite is installed on this Mac." buttons {"OK"} default button "OK" with title appTitle with icon note
			return
		end if
		set dupes to my duplicateGroups(installed)
		set msg to my summary(installed, libraryPaths, dupes)
		if (count of dupes) > 0 then
			set btns to {"Quit", "Clean Up Duplicates...", "Remove..."}
		else
			set btns to {"Quit", "Remove..."}
		end if
		set choice to button returned of (display dialog msg buttons btns default button (item -1 of btns) cancel button "Quit" with title appTitle with icon note)
		-- Back (or Cancel) in a flow comes back here; Quit above ends the app.
		try
			if choice is "Remove..." then
				my removeFlow(tool, installed, libraryPaths)
			else if choice is "Clean Up Duplicates..." then
				my duplicatesFlow(tool, installed, dupes)
			end if
		on error errText number errNum
			if errNum is not -128 then display dialog errText buttons {"OK"} default button "OK" with title appTitle with icon stop
		end try
	end repeat
end run

-- -- Reading what is installed --
-- mac-uninstall --tsv: piece, format, place, path, version, built, day, keep, copies;
-- then "library<TAB>path" lines.
on readInstalled(tool)
	set out to do shell script quoted form of tool & " --tsv"
	set installed to {}
	set libraryPaths to {}
	set savedDelims to AppleScript's text item delimiters
	set AppleScript's text item delimiters to tab
	repeat with ln in paragraphs of out
		set lineText to contents of ln
		if lineText is not "" then
			set f to text items of lineText
			if (item 1 of f) is "library" and (count of f) is 2 then
				set end of libraryPaths to item 2 of f
			else if (count of f) is 9 then
				set end of installed to {pName:item 1 of f, pFormat:item 2 of f, pPlace:item 3 of f, pPath:item 4 of f, pVersion:item 5 of f, pDay:item 7 of f, pKeep:item 8 of f, pCopies:(item 9 of f) as integer}
			end if
		end if
	end repeat
	set AppleScript's text item delimiters to savedDelims
	return {installed, libraryPaths}
end readInstalled

on placeLabel(p)
	if p is "home" then return "for you only"
	return "for everyone"
end placeLabel

on formatLabel(f)
	if f is "app" then return "App"
	return f
end formatLabel

-- The pieces, one entry per piece and place, in the order found:
-- {{label, name, place, {paths}}, ...}
on pieceEntries(installed)
	set entries to {}
	repeat with c in installed
		set k to (pName of c) & " / " & (pPlace of c)
		set hit to 0
		repeat with i from 1 to count of entries
			if item 5 of item i of entries is k then set hit to i
		end repeat
		if hit is 0 then
			set end of entries to {"", pName of c, pPlace of c, {pPath of c}, k, {my formatLabel(pFormat of c)}}
		else
			set e to item hit of entries
			set end of item 4 of e to pPath of c
			set end of item 6 of e to my formatLabel(pFormat of c)
		end if
	end repeat
	repeat with e in entries
		set item 1 of e to (item 2 of e) & ", " & my placeLabel(item 3 of e) & " (" & my joinList(item 6 of e, ", ") & ")"
	end repeat
	return entries
end pieceEntries

-- Pieces installed twice: {{name, format, {copies...}}, ...}
on duplicateGroups(installed)
	set groups to {}
	repeat with c in installed
		if (pCopies of c) > 1 then
			set hit to 0
			repeat with i from 1 to count of groups
				set g to item i of groups
				if (item 1 of g) is (pName of c) and (item 2 of g) is (pFormat of c) then set hit to i
			end repeat
			if hit is 0 then
				set end of groups to {pName of c, pFormat of c, {contents of c}}
			else
				set end of item 3 of item hit of groups to contents of c
			end if
		end if
	end repeat
	return groups
end duplicateGroups

on summary(installed, libraryPaths, dupes)
	set entries to my pieceEntries(installed)
	set msg to "Installed on this Mac:" & return
	if (count of entries) is 0 then set msg to msg & return & "  No plug-ins or apps of the suite." & return
	repeat with e in entries
		set msg to msg & return & "  " & (item 1 of e)
	end repeat
	if (count of libraryPaths) > 0 then set msg to msg & return & "  Your MTILT library (takes, styles, choices)"
	set msg to msg & return & return & "\"For you only\" is ~/Library and ~/Applications; \"for everyone\" is /Library and /Applications."
	if (count of dupes) > 0 then
		set msg to msg & return & return & ((count of dupes) as text) & " installed twice, once in each place: Clean Up Duplicates keeps the newest copy."
	end if
	return msg
end summary

-- -- Remove --
on removeFlow(tool, installed, libraryPaths)
	set entries to my pieceEntries(installed)
	set labels to {}
	repeat with e in entries
		set end of labels to item 1 of e
	end repeat
	set libLabel to "Your MTILT library: takes, styles and choices"
	if (count of libraryPaths) > 0 then set end of labels to libLabel
	set picked to choose from list labels with title appTitle with prompt "Choose what to move to the Trash (Command-click for several). Your library stays unless you choose it." OK button name "Continue" cancel button name "Back" with multiple selections allowed
	if picked is false then return
	set paths to {}
	set takeLibrary to false
	set listing to ""
	repeat with p in picked
		set p to contents of p
		if p is libLabel then
			set takeLibrary to true
		else
			repeat with e in entries
				if (item 1 of e) is p then set paths to paths & (item 4 of e)
			end repeat
		end if
		set listing to listing & return & "  " & p
	end repeat
	set libNote to ""
	if not takeLibrary and (count of libraryPaths) > 0 then set libNote to return & return & "Your library stays where it is."
	display dialog "These go to the Trash:" & return & listing & libNote & return & return & "Nothing is deleted: Put Back in the Trash brings it back. For what is installed for everyone, macOS asks for an administrator's password." buttons {"Back", "Move to Trash"} default button "Move to Trash" cancel button "Back" with title appTitle with icon caution
	set args to ""
	repeat with p in paths
		set args to args & " --path " & quoted form of (contents of p)
	end repeat
	if takeLibrary then set args to args & " --library"
	my runTool(tool, args)
end removeFlow

-- -- Duplicates --
on copyLine(c)
	set v to pVersion of c
	if v is "" then
		set v to "no version"
	else
		set v to "version " & v
	end if
	return "the copy " & my placeLabel(pPlace of c) & " (" & v & ", dated " & (pDay of c) & ")"
end copyLine

on duplicatesFlow(tool, installed, dupes)
	set msg to "These are installed twice. Hosts load both, and may show the older one." & return
	repeat with g in dupes
		set msg to msg & return & (item 1 of g) & " " & my formatLabel(item 2 of g) & ":"
		repeat with c in (item 3 of g)
			if (pKeep of c) is "1" then
				set msg to msg & return & "  keep " & my copyLine(c)
			else
				set msg to msg & return & "  move " & my copyLine(c)
			end if
		end repeat
	end repeat
	set msg to msg & return & return & "The newest is the higher version, or with the same version the one with the newest files."
	set choice to button returned of (display dialog msg buttons {"Back", "Let Me Choose...", "Keep the Newest"} default button "Keep the Newest" cancel button "Back" with title appTitle with icon note)
	set paths to {}
	if choice is "Keep the Newest" then
		repeat with g in dupes
			repeat with c in (item 3 of g)
				if (pKeep of c) is not "1" then set end of paths to pPath of c
			end repeat
		end repeat
	else
		repeat with g in dupes
			set labels to {}
			set newest to ""
			repeat with c in (item 3 of g)
				set l to my copyLine(c)
				set end of labels to l
				if (pKeep of c) is "1" then set newest to l
			end repeat
			set picked to choose from list labels with title appTitle with prompt "Which copy of " & (item 1 of g) & " (" & my formatLabel(item 2 of g) & ") stays? The other goes to the Trash." default items {newest} OK button name "Keep This One" cancel button name "Back"
			if picked is false then return
			repeat with c in (item 3 of g)
				if my copyLine(c) is not (item 1 of picked) then set end of paths to pPath of c
			end repeat
		end repeat
	end if
	if (count of paths) is 0 then return
	set args to ""
	repeat with p in paths
		set args to args & " --path " & quoted form of (contents of p)
	end repeat
	my runTool(tool, args)
end duplicatesFlow

-- -- Doing it --
on runTool(tool, args)
	set failed to false
	try
		set out to do shell script quoted form of tool & " --gui" & args
	on error errText number errNum
		if errNum is -128 then error number -128
		set out to errText
		set failed to true
	end try
	-- Receipts in /var/db/receipts need an administrator; one password for all of them.
	set receipts to {}
	set shown to {}
	set savedDelims to AppleScript's text item delimiters
	set AppleScript's text item delimiters to tab
	repeat with ln in paragraphs of out
		set lineText to contents of ln
		if lineText starts with "forget-system" then
			set end of receipts to text item 2 of lineText
		else if lineText is not "" then
			set end of shown to lineText
		end if
	end repeat
	set AppleScript's text item delimiters to savedDelims
	if (count of receipts) > 0 then
		set cmd to ""
		repeat with r in receipts
			set cmd to cmd & "/usr/sbin/pkgutil --forget " & quoted form of (contents of r) & " >/dev/null; "
		end repeat
		try
			do shell script cmd with prompt "Uninstall MTILT Suite needs your password to update the installer's records of what is installed for everyone." with administrator privileges
		on error number errNum
			if errNum is -128 then
				set end of shown to "The installer's records still list what was removed (you chose Cancel); that only matters to the installer."
			end if
		end try
	end if
	set reportText to my joinList(shown, return)
	if failed then
		display dialog "Some of it could not be moved:" & return & return & reportText buttons {"OK"} default button "OK" with title appTitle with icon caution
	else
		set extra to ""
		if reportText contains "Audio Unit" then set extra to return & return & "Restart Logic, or rescan in your host, to see the change."
		display dialog "Done. Everything chosen is in the Trash." & extra buttons {"OK"} default button "OK" with title appTitle with icon note
	end if
end runTool

on joinList(l, sep)
	set savedDelims to AppleScript's text item delimiters
	set AppleScript's text item delimiters to sep
	set s to l as text
	set AppleScript's text item delimiters to savedDelims
	return s
end joinList
