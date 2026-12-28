"""The film everything there was photographed on, as a strip of colours for the shader that dyes the animals as they're drawn: python tone.py  (needs bpy)
24 squares side by side (blue), each 24 across (red) and 24 up (green, dark first), of light from 2^-9 to 2^3."""
import bpy,os,numpy as np
N=24; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/pals/pillow/tone.png')
s=bpy.context.scene; s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGB'; s.render.dither_intensity=0
v=2.**(-9+12*np.arange(N)/(N-1)); P=np.ones((N,N*N,4),'f')
for b in range(N): P[:,b*N:b*N+N,0]=v[None,:]; P[:,b*N:b*N+N,1]=v[:,None]; P[:,b*N:b*N+N,2]=v[b]
im=bpy.data.images.new('t',N*N,N,float_buffer=True); im.colorspace_settings.name='Linear Rec.709'; im.pixels.foreach_set(P[::-1].ravel()); im.update(); im.save_render(os.path.abspath(OUT),scene=s)
