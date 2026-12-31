// Offscreen GLES2 fragment-shader benchmark (EGL surfaceless). Usage: ./gpubench [seconds]
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec/1e9;}
static const char*vs="attribute vec2 p;varying vec2 uv;void main(){uv=p*0.5+0.5;gl_Position=vec4(p,0.,1.);}";
static const char*fs="precision highp float;varying vec2 uv;uniform float t;void main(){vec2 z=uv*3.0-1.5;float a=0.;"
"for(int i=0;i<64;i++){z=vec2(z.x*z.x-z.y*z.y,2.*z.x*z.y)+vec2(-0.8+0.1*sin(t),0.156);a+=step(dot(z,z),4.);}"
"gl_FragColor=vec4(a/64.,uv,1.);}";
static GLuint sh(GLenum ty,const char*s){GLuint h=glCreateShader(ty);glShaderSource(h,1,&s,0);glCompileShader(h);GLint ok;glGetShaderiv(h,GL_COMPILE_STATUS,&ok);if(!ok){char b[512];glGetShaderInfoLog(h,512,0,b);fprintf(stderr,"%s\n",b);exit(1);}return h;}
int main(int c,char**v){double secs=c>1?atof(v[1]):10;
 PFNEGLGETPLATFORMDISPLAYEXTPROC gpd=(void*)eglGetProcAddress("eglGetPlatformDisplayEXT");
 EGLDisplay d=gpd(EGL_PLATFORM_SURFACELESS_MESA,EGL_DEFAULT_DISPLAY,0); eglInitialize(d,0,0); eglBindAPI(EGL_OPENGL_ES_API);
 EGLint ca[]={EGL_RENDERABLE_TYPE,EGL_OPENGL_ES2_BIT,EGL_NONE};EGLConfig cf;EGLint n;eglChooseConfig(d,ca,&cf,1,&n);
 EGLint xa[]={EGL_CONTEXT_CLIENT_VERSION,2,EGL_NONE};EGLContext x=eglCreateContext(d,cf,EGL_NO_CONTEXT,xa);
 eglMakeCurrent(d,EGL_NO_SURFACE,EGL_NO_SURFACE,x);
 printf("renderer: %s\n",glGetString(GL_RENDERER));
 int W=1920,H=1080;GLuint tex,fb;glGenTextures(1,&tex);glBindTexture(GL_TEXTURE_2D,tex);glTexImage2D(GL_TEXTURE_2D,0,GL_RGBA,W,H,0,GL_RGBA,GL_UNSIGNED_BYTE,0);
 glGenFramebuffers(1,&fb);glBindFramebuffer(GL_FRAMEBUFFER,fb);glFramebufferTexture2D(GL_FRAMEBUFFER,GL_COLOR_ATTACHMENT0,GL_TEXTURE_2D,tex,0);
 glViewport(0,0,W,H);GLuint pr=glCreateProgram();glAttachShader(pr,sh(GL_VERTEX_SHADER,vs));glAttachShader(pr,sh(GL_FRAGMENT_SHADER,fs));
 glBindAttribLocation(pr,0,"p");glLinkProgram(pr);glUseProgram(pr);GLint ut=glGetUniformLocation(pr,"t");
 float q[]={-1,-1,1,-1,-1,1,1,1};glVertexAttribPointer(0,2,GL_FLOAT,0,0,q);glEnableVertexAttribArray(0);
 int fr=0;double t0=now(),t;while((t=now()-t0)<secs){glUniform1f(ut,(float)t);glDrawArrays(GL_TRIANGLE_STRIP,0,4);glFinish();fr++;}
 printf("frames=%d seconds=%.2f fps=%.2f (1920x1080, 64-iteration fractal shader)\n",fr,t,fr/t);return 0;}
