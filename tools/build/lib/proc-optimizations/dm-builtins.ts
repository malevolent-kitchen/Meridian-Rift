// These names come from /proc, /verb and /var in the DM 516.1689 reference. The list includes names from built-in types.
export const builtins = `
ASSERT Add AddCredits AllowUpload Blend Bump CGI CRASH Center CheckPassport Clear ClearMedal
Click Close Columns Command Copy Crop Cross Crossed Cut DblClick Del Dot DrawBox EXCEPTION East
Enter Entered Error ErrorMsg Execute Exit Exited Export ExportText Find Flip Flush GetAPI
GetColumn GetConfig GetCredits GetMedal GetPixel GetRowData GetScores Height IconStates Import
ImportText Insert Interpolate Invert IsBanned IsByondMember IsSubscribed Join Lock Login Logout
MapColors MeasureText MouseDown MouseDrag MouseDrop MouseEntered MouseExited MouseMove MouseUp
MouseWheel Move Multiply New NextRow Normalize North Northeast Northwest Open OpenPort
PayCredits Profile REGEX_QUOTE Read Reboot Remove RemoveAll RenderIcon Replace Repop Reset
RowsAffected Scale SendPage SetAPI SetConfig SetIntensity SetMedal SetScores Shift SoundQuery
South Southeast Southwest Splice Stat Subtract Swap SwapColor Tick Topic Translate Turn Uncross
Uncrossed Unlock West Width Write abs address addtext alert alist alpha animate
animate_movement appearance appearance_flags arccos arcsin arctan area arglist args arguments
ascii2text astype atom authenticate blend_mode block bound_height bound_pixloc bound_width
bound_x bound_y bounds bounds_dist break browse browse_rsc byond_build byond_version
cache_lifespan call call_ext callee caller cd ceil channel ckey ckeyEx clamp client cmptext
cmptextEx color command_text computer_id connection const contents continue control_freak
copytext cos cpu default_verb_category del density desc dir do echo edge_limit environment eof
executor eye falloff fcopy fcopy_rsc fdel fexists file file2text filter filters final
findlasttext findlasttextEx findtext findtextEx flags flick flist floor for fps fract frequency
ftime ftp game_state gender generator get_dir get_dist get_step get_step_away get_step_rand
get_step_to get_step_towards get_steps_to glide_size global goto gradient group hascall hearers
host html_decode html_encode hub hub_password icon icon_size icon_state icon_states icon_w
icon_z if image images inactivity index infra_luminosity initial input internet_address
invisibility isarea isfile isicon isinf islist isloc ismob ismovable isnan isnull isnum isobj
ispath ispointer issaved istext isturf istype jointext json_decode json_encode key layer
lazy_eye len length lentext lerp link list list2params load_ext load_resource loc locate locs
log loop_checks lowertext luminosity map_cpu map_format maptext maptext_height maptext_width
maptext_x maptext_y match matrix max maxx maxy maxz md5 min missile mob mouse_drag_pointer
mouse_drop_pointer mouse_drop_zone mouse_opacity mouse_over_pointer mouse_pointer_icon
movement_mode name nameof new newlist next noise_hash nonspantext num2text obounds offset
ohearers opacity orange output overlays override oview oviewers pan params params2list
parent_type particles perspective pick pitch pixel_step_size pixel_w pixel_x pixel_y pixel_z
pixloc plane port preload_rsc priority prob process rand rand_seed range reachable realtime ref
refcount regex render_source render_target repeat replacetext replacetextEx return rgb rgb2num
roll round run screen screen_loc script see_in_dark see_infrared see_invisible set sha1 shell
show_map show_popup_menus show_verb_panel shutdown sight sign sin size sleep sleep_offline
sorttext sorttextEx sound spantext spawn splicetext splittext sqrt src startup stat statobj
statpanel status step step_away step_rand step_size step_to step_towards step_x step_y suffix
switch system_type tag tan text text2ascii text2file text2num text2path throw tick_lag
tick_usage time time2text timeofday timezone tmp transform trimtext trunc try turf turn type
typesof underlays uppertext url url_decode url_encode usr values_cut_over values_cut_under
values_dot values_product values_sum var vars vector verbs version view viewers virtual_eye
vis_contents vis_flags vis_locs visibility volume wait walk walk_away walk_rand walk_to
walk_towards while winclone winexists winget winset winshow x xyz y z
`.trim().split(/\s+/);
