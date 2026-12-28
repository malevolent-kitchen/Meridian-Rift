// import { ByondUi } from 'tgui-core/components'; // @mod REMOVAL - native UI menu avoidance
import { ByondUi } from '../../layouts/ByondUi'; // @mod ADDITION - native UI menu avoidance

/* // @mod REMOVAL START - caller-owned preview geometry
export const CharacterPreview = (props: { height: string; id: string }) => {
*/ // @mod REMOVAL END
// @mod ADDITION START
export const CharacterPreview = (props: {
  className?: string;
  width?: string;
  height: string;
  id: string;
}) => {
// @mod ADDITION END
  const { width = '272px' } = props; // @mod ADDITION
  return (
    <ByondUi
      className={props.className} // @mod ADDITION - caller-owned preview geometry
      width={width} // @mod WAS: width="220px"
      height={props.height}
      params={{
        id: props.id,
        type: 'map',
      }}
    />
  );
};
