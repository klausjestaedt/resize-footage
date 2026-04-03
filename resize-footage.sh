#!/usr/bin/env bash
# ---------------------------------------------------------------------------------------------------------
#             Script: resize-footage.sh
#
#        Description: This script serves to create a mirror of pictures and videos in reduced
#                     resolution and filesize by keeping the original folder structure.
#                     
#                     The author manages his footage library of 300G to create a 20G mirror
#                     which is ok for usage in Nextcloud and an online foto-library website.
#
#                     Check and configure the variables in the section CONFIGURATION.
#                     You can safely run the script, before it starts to work,
#                     it will show you a summary and wait for you to confirm or stop execution.
#                     The script will check prerequisites and inform you if and what to do.
#
#                     Files will always be converted to .jpg or .mp4
#                     The old extension will stay for information and .jpg or .mp4 added
#
# See README.md here: https://github.com/klausjestaedt/resize-footage
#
#  Script v1.0 video: https://www.youtube.com/(will follow soon)
#
#             Author: Klaus Jestädt
#            Created: 22.03.2026  Version: 1.0
#
#       Dependencies: Installed *nix system with Bash, ImageMagick, ffmpeg (supporting: libx264 and aac)
#
#            License: MIT
# ---------------------------------------------------------------------------------------------------------



### CONFIGURATION ###############################################################

# set to no if you want to skip existing destination files (same filename)
override_existing_fotos="no"
override_existing_videos="no"

# file prefix to add to target filename
file_prefix="resized_"

# Folder that contains the source footage material and subfolders
# Do not use ~ here, always full path!
src="/home/kj/resizer/Quellfotos"

# Target folder where folder structure and footage will be stored
# Do not use ~ here, always full path!
# Needs not yet to exist
dst="/home/kj/resizer/verkleinert-brainmade/"

# Fotos
fotos="yes"		# no will ignore fotos
fotos_max_x="1000"	# max pixels width
fotos_max_y="1000"	# max pixels height
fotos_quality="75"	# 70-80% is a good default value

# Add other extensions, but check that imagemagick can handle it
image_extensions=("jpg" "jpeg" "png" "gif" "bmp" "tiff" "svg" "webp")

# Videos
videos="yes"		# no will ignore videos
video_max_x="720"	# max pixels width
video_max_y="720"	# max pixels height

# ffmpeg loglevels from nothing to flooding:
# quiet panic fatal error warning info verbose debug trace
ffmpeg_debug="-loglevel quiet"

# Add other extensions, but check that ffmpeg can handle it
video_extensions=("mp4" "avi" "mkv" "mov" "wmv" "flv" "webm" "m4v" "3gp" "mpg" )

#################################################################################



### CHECKS ######################################################################

# Check if "magick" or "convert" from "imagemagick" is available
# convert is depricated, preferring magick
which magick >/dev/null 2>&1
if [[ $? == 0 ]]; then
	picturetool="magick"
else
	which convert >/dev/null 2>&1
	if [[ $? == 0 ]]; then
		picturetool="convert"
	else
		echo "Please install imagemagick first, then rerun this script, exiting.."
		exit 1
	fi
fi

# Check if ffmpeg ist installed and supports libx264 and aac for maximum browser compatibility.
which ffmpeg >/dev/null 2>&1
if [[ $? == 0 ]]; then
	# Check for enoder libx264
	ffmpeg -hide_banner -encoders | grep -q libx264
	if [[ $? != 0 ]]; then
		echo -e "\nYour ffmpeg does not support the codec libx264"
		echo "Some distros need to replace ffmpeg-free by ffmpeg or ffmpeg-bin"
		echo "to support codecs like libx264"
		exit 2
	fi
	# Check for encoder aac
	ffmpeg -hide_banner -encoders | grep -q aac
	if [[ $? != 0 ]]; then
		echo -e "\nYour ffmpeg does not support the codec aac"
		echo "Some distros need to replace ffmpeg-free by ffmpeg or ffmpeg-bin"
		echo "to support codecs like libx264"
		exit 3
	fi
else
	echo -e "\nPlease install ffmpeg first, then rerun this script, exiting.."
	echo "Some distros need to replace ffmpeg-free by ffmpeg or ffmpeg-bin"
	echo "to support codecs like libx264"
	exit 4
fi

# Check if source directory exists
if [[ ! -d "$src" ]]; then
	echo -e "\nThe source directory: ${src} does not exist, exiting.."
	exit 5
fi



### SHOW SUMMARY AND ASK USER ###################################################
clear
cat << EOF

Summary for a recursive picures/videos resize batch run

        source directory: $src
        target directory: $dst
             file prefix: $file_prefix

            Resize fotos: $fotos
EOF
if [[ "$fotos" == "yes" ]]; then
	echo " override existing fotos: $override_existing_fotos"
	echo "          max x/y pixels: ${fotos_max_x}x${fotos_max_y}"
	echo "                 quality: ${fotos_quality}%"
	echo
fi
echo "           Resize videos: $videos"
if [[ "$videos" == "yes" ]]; then
	echo "override existing videos: $override_existing_videos"
	echo "          max x/y pixels: ${video_max_x}x${video_max_y}"
fi
echo
read -p "to proceed type » yes « any other will quit: " answer
[ "$answer" != "yes" ] && exit 6



### Check if destination directory exists #######################################
if [[ ! -d "$dst" ]]; then
	mkdir -p "$dst"
	if [[ $? == 0 ]]; then
		echo -e "\nDestination folder successfully created\n"
	else
		echo -e "\nDestination directory: ${dst} can't be created, exiting.."
		exit 7
	fi
fi	



### Function checks file extension, returns:  Picture, Video, Unknown ###########
check_file_type(){
	local filename="$1"
	local ext="${filename##*.}" # extracts file extension after the last dot
	ext=$(echo "$ext" | tr '[:upper:]' '[:lower:]') # concert to lower characters

	if [[ " ${image_extensions[*]} " =~ " $ext " ]]; then
		echo "Picture"
	elif [[ " ${video_extensions[*]} " =~ " $ext " ]]; then
		echo "Video"
	else
		echo "Unknown"
	fi
}



### Recursive iteration on all files in the source directory ####################
find "$src" -type f -print0 | while IFS= read -r -d '' "file"; do
	# save some details to create the target file/folder structure
	srcpath="${file%/*}"			# path to directory of the sourcefile
	srcfile="${file##*/}"			# name of the file
	relative_srcpath="${srcpath#"$src"}"
	relative_srcpath="${relative_srcpath#/}"

	# Analyze if Picture, Video oder Unknown
	filetype=$(check_file_type "$srcfile")

	[[ ! -d "${dst}/${relative_srcpath}" ]] && mkdir -p "${dst}/${relative_srcpath}"


	if [[ "$filetype" == "Picture" && "$fotos" == "yes" ]]; then
		# File is a picture
		[[ "$override_existing_fotos" == "no" && -f "${dst}/${relative_srcpath}/${file_prefix}${srcfile}.jpg" ]] && { echo "file exists .. ignoring: $file" && continue; }
		echo -e "$picturetool creates new file: ${dst}${relative_srcpath}/${file_prefix}${srcfile}.jpg"
		"$picturetool" -- "$file" -resize ${fotos_max_x}x${fotos_max_y} -quality $fotos_quality "${dst}/${relative_srcpath}/${file_prefix}${srcfile}.jpg"
	elif [[ "$filetype" == "Video" && "$videos" == "yes" ]]; then
		# File is a video
		[[ "$override_existing_videos" == "no" && -f "${dst}/${relative_srcpath}/${file_prefix}${srcfile}.mp4" ]] && { echo "file exists .. ignoring: $file" && continue; }
		echo -e "ffmpeg creates new file: ${dst}/${relative_srcpath}/${file_prefix}${srcfile}.mp4"
		ffmpeg -nostdin $ffmpeg_debug -i "$file" \
			-vf "scale='min(${video_max_x},iw)':'min(${video_max_y},ih)':force_original_aspect_ratio=decrease, pad=ceil(iw/2)*2:ceil(ih/2)*2" \
			-c:v libx264 \
			-crf 24 \
			-preset medium \
			-profile:v high \
			-level 4.1 \
			-pix_fmt yuv420p \
			-c:a aac \
			-b:a 128k \
			-movflags +faststart \
			-y \
			"${dst}/${relative_srcpath}/${file_prefix}${srcfile}.mp4"
	elif [[ "$filetype" != "Picture" && "$filetype" != "Video" ]]; then
		echo "Unbekannter Dateityp: $file"
		continue
	fi
done

exit 0
